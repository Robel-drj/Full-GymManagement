import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { finalize } from 'rxjs';
import { OwnerAuth } from '../../auth/owner-auth';

interface Recipient {
  id: string;
  fullName: string;
}

@Component({
  selector: 'app-trainer-messages',
  imports: [FormsModule],
  templateUrl: './trainer-messages.html',
  styleUrl: './triner-messages.css',
})
export class TrainerMessages {
  private readonly http = inject(HttpClient);
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);

  search = '';
  memberId = '';
  subject = '';
  body = '';

  readonly recipients = signal<Recipient[]>([]);
  readonly searching = signal(false);
  readonly searched = signal(false);
  readonly sending = signal(false);
  readonly error = signal('');
  readonly notice = signal('');

  findRecipients(): void {
    if (this.searching() || this.sending()) return;

    const headers = this.authHeaders();
    if (!headers) return;

    this.memberId = '';
    this.recipients.set([]);
    this.searched.set(false);
    this.error.set('');
    this.notice.set('');
    this.searching.set(true);

    this.http
      .get<{ members: Recipient[] }>('/api/messages/recipients', {
        headers,
        params: { search: this.search.trim() },
      })
      .pipe(finalize(() => this.searching.set(false)))
      .subscribe({
        next: ({ members }) => {
          this.recipients.set(members);
          this.searched.set(true);
        },
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  sendMessage(): void {
    if (this.sending() || this.searching()) return;

    this.error.set('');
    this.notice.set('');

    const recipient = this.recipients().find((member) => member.id === this.memberId);
    const subject = this.subject.trim();
    const body = this.body.trim();

    if (!recipient || !subject || !body) {
      this.error.set('Choose a recipient and enter a subject and message.');
      return;
    }

    const headers = this.authHeaders();
    if (!headers) return;

    this.sending.set(true);

    this.http
      .post('/api/messages', { memberId: recipient.id, subject, body }, { headers })
      .pipe(finalize(() => this.sending.set(false)))
      .subscribe({
        next: () => {
          this.memberId = '';
          this.subject = '';
          this.body = '';
          this.notice.set(`Message sent to ${recipient.fullName}.`);
        },
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  private authHeaders() {
    const token = this.auth.token();

    if (!token) {
      void this.router.navigateByUrl('/login');
      return null;
    }

    return { Authorization: `Bearer ${token}` };
  }

  private showError(error: HttpErrorResponse): void {
    if (error.status === 401 || error.status === 403) {
      this.auth.clearSession();
      void this.router.navigateByUrl('/login');
      return;
    }

    this.error.set(error.error?.message ?? 'Could not complete the message request.');
  }
}
