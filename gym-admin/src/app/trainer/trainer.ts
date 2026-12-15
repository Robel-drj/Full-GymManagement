import { DatePipe } from '@angular/common';
import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { finalize } from 'rxjs';
import { OwnerAuth } from '../auth/owner-auth';

interface TrainingPost {
  id: string;
  title: string;
  body: string;
  videoUrl: string | null;
  authorName: string;
  createdAt: string;
  imageUrl: string | null;
  videoPlaybackUrl: string | null;
}

@Component({
  selector: 'app-trainer',
  imports: [FormsModule, DatePipe],
  templateUrl: './trainer.html',
  styleUrl: './trainer.css',
})
export class Trainer implements OnInit {
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);
  private readonly http = inject(HttpClient);
  private readonly postsUrl = '/api/training/posts';

  readonly user = this.auth.user;
  readonly posts = signal<TrainingPost[]>([]);
  readonly loading = signal(false);
  readonly loaded = signal(false);
  readonly publishing = signal(false);
  readonly error = signal('');
  readonly notice = signal('');

  title = '';
  body = '';
  videoUrl = '';

  ngOnInit(): void {
    this.loadPosts();
  }

  loadPosts(): void {
    if (this.loading() || this.publishing()) return;

    const token = this.auth.token();
    if (!token) {
      this.signOut();
      return;
    }

    this.loading.set(true);
    this.error.set('');

    this.http
      .get<{ posts: TrainingPost[] }>(this.postsUrl, {
        headers: { Authorization: `Bearer ${token}` },
      })
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: ({ posts }) => {
          this.posts.set(posts);
          this.loaded.set(true);
        },
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  publishPost(mediaInput: HTMLInputElement): void {
    if (this.loading() || this.publishing()) return;

    const token = this.auth.token();
    if (!token) {
      this.signOut();
      return;
    }

    this.error.set('');
    this.notice.set('');

    const title = this.title.trim();
    const body = this.body.trim();
    const videoUrl = this.videoUrl.trim();

    if (!title || !body) {
      this.error.set('Enter a title and write your post.');
      return;
    }
const file = mediaInput.files?.[0];

if (file && videoUrl) {
  this.error.set('Choose either a file or a video link.');
  return;
}

const formData = new FormData();
formData.append('title', title);
formData.append('body', body);

if (file) formData.append('media', file);
if (videoUrl) formData.append('videoUrl', videoUrl);
    this.publishing.set(true);

    this.http
      .post<{ post: TrainingPost }>(this.postsUrl, formData, {
        headers: { Authorization: `Bearer ${token}` },
      })
      .pipe(finalize(() => this.publishing.set(false)))
      .subscribe({
        next: ({ post }) => {
          this.posts.update((posts) => [post, ...posts].slice(0, 50));
          this.title = '';
          this.body = '';
          this.videoUrl = '';
          this.notice.set('Post published.');
          mediaInput.value = '';
        },
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  signOut(): void {
    this.auth.clearSession();
    void this.router.navigateByUrl('/login');
  }

  private showError(error: HttpErrorResponse): void {
    if (error.status === 401 || error.status === 403) {
      this.signOut();
      return;
    }

    this.error.set(error.error?.message ?? 'Could not complete the post request. Try again.');
  }
}
