import { DatePipe } from '@angular/common';
import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { finalize, forkJoin } from 'rxjs';
import { OwnerAuth } from '../../auth/owner-auth';

interface TrainingPost {
  id: string;
  title: string;
  createdAt: string;
}

interface TrainingEvent {
  id: string;
  title: string;
  startsAt: string;
}

@Component({
  selector: 'app-trainer-dashboard',
  imports: [DatePipe, RouterLink],
  templateUrl: './trainer-dashboard.html',
  styleUrl: './trainer-dashboard.css',
})
export class TrainerDashboard implements OnInit {
  private readonly http = inject(HttpClient);
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);

  readonly user = this.auth.user;
  readonly nextEvent = signal<TrainingEvent | null>(null);
  readonly latestPost = signal<TrainingPost | null>(null);
  readonly loading = signal(false);
  readonly loaded = signal(false);
  readonly error = signal('');

  ngOnInit(): void {
    this.refresh();
  }

  refresh(): void {
    if (this.loading()) return;

    const token = this.auth.token();
    if (!token) {
      void this.router.navigateByUrl('/login');
      return;
    }

    this.loading.set(true);
    this.error.set('');

    const options = { headers: { Authorization: `Bearer ${token}` } };

    forkJoin({
      posts: this.http.get<{ posts: TrainingPost[] }>('/api/training/posts', options),
      events: this.http.get<{ events: TrainingEvent[] }>('/api/training/events', options),
    })
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: ({ posts, events }) => {
          const now = Date.now();

          this.latestPost.set(posts.posts[0] ?? null);
          this.nextEvent.set(
            events.events.find((event) => Date.parse(event.startsAt) >= now) ?? null,
          );
          this.loaded.set(true);
        },
        error: (error: HttpErrorResponse) => {
          if (error.status === 401 || error.status === 403) {
            this.auth.clearSession();
            void this.router.navigateByUrl('/login');
            return;
          }

          this.error.set('Could not load the trainer dashboard. Try Refresh.');
        },
      });
  }
}
