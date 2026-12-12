import { DatePipe } from '@angular/common';
import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { finalize } from 'rxjs';
import { OwnerAuth } from '../../auth/owner-auth';

interface TrainingEvent {
  id: string;
  title: string;
  description: string | null;
  startsAt: string;
  endsAt: string;
}

@Component({
  selector: 'app-trainer-events',
  imports: [FormsModule, DatePipe],
  templateUrl: './events.html',
  styleUrl: './events.css',
})
export class Events implements OnInit {
  private readonly http = inject(HttpClient);
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);
  private readonly url = '/api/training/events';

  title = '';
  description = '';
  startsAt = '';
  endsAt = '';

  readonly events = signal<TrainingEvent[]>([]);
  readonly loading = signal(false);
  readonly loaded = signal(false);
  readonly saving = signal(false);
  readonly error = signal('');
  readonly notice = signal('');

  ngOnInit(): void {
    this.loadEvents();
  }

  loadEvents(): void {
    if (this.loading() || this.saving()) return;

    const options = this.requestOptions();
    if (!options) return;

    this.loading.set(true);
    this.error.set('');

    this.http
      .get<{ events: TrainingEvent[] }>(this.url, options)
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: ({ events }) => {
          this.events.set(events);
          this.loaded.set(true);
        },
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  createEvent(): void {
    if (this.saving() || this.loading()) return;

    this.error.set('');
    this.notice.set('');

    const title = this.title.trim();

    if (!title || !this.startsAt || !this.endsAt || this.endsAt <= this.startsAt) {
      this.error.set('Enter a title and choose an end time after the start time.');
      return;
    }

    const options = this.requestOptions();
    if (!options) return;

    const body = {
      title,
      description: this.description.trim(),
      startsAt: `${this.startsAt}:00+03:00`,
      endsAt: `${this.endsAt}:00+03:00`,
    };

    this.saving.set(true);

    this.http
      .post<{ event: TrainingEvent }>(this.url, body, options)
      .pipe(finalize(() => this.saving.set(false)))
      .subscribe({
        next: ({ event }) => {
          this.events.update((events) =>
            [...events, event]
              .filter((item) => Date.parse(item.endsAt) > Date.now())
              .sort((a, b) => Date.parse(a.startsAt) - Date.parse(b.startsAt))
              .slice(0, 50),
          );
          this.title = '';
          this.description = '';
          this.startsAt = '';
          this.endsAt = '';
          this.notice.set('Event scheduled.');
        },
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  private requestOptions() {
    const token = this.auth.token();

    if (!token) {
      void this.router.navigateByUrl('/login');
      return null;
    }

    return { headers: { Authorization: `Bearer ${token}` } };
  }

  private showError(error: HttpErrorResponse): void {
    if (error.status === 401 || error.status === 403) {
      this.auth.clearSession();
      void this.router.navigateByUrl('/login');
      return;
    }

    this.error.set(error.error?.message ?? 'Could not complete the event request.');
  }
}
