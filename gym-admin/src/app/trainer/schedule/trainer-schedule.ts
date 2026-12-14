import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { finalize, switchMap } from 'rxjs';
import { OwnerAuth } from '../../auth/owner-auth';

interface ScheduleSlot {
  id: string;
  weekday: number;
  startsAt: string;
  endsAt: string;
  description: string;
}

@Component({
  selector: 'app-trainer-schedule',
  imports: [FormsModule],
  templateUrl: './trainer-schedule.html',
  styleUrl: './trainer-schedule.css',
})
export class TrainerSchedule implements OnInit {
  private readonly api = '/api/training/schedule';
  private readonly http = inject(HttpClient);
  private readonly auth = inject(OwnerAuth);

  readonly days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  readonly slots = signal<ScheduleSlot[]>([]);
  readonly busy = signal(false);
  readonly error = signal('');

  weekday = 1;
  startsAt = '';
  endsAt = '';
  description = '';

  ngOnInit(): void {
    this.loadSchedule();
  }

  loadSchedule(): void {
    const headers = this.startRequest();
    if (!headers) return;

    this.http
      .get<{ schedule: ScheduleSlot[] }>(this.api, { headers })
      .pipe(finalize(() => this.busy.set(false)))
      .subscribe({
        next: ({ schedule }) => this.slots.set(schedule),
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  createSlot(): void {
    if (
      !this.startsAt ||
      !this.endsAt ||
      this.endsAt <= this.startsAt ||
      !this.description.trim()
    ) {
      this.error.set('Enter a description and an end time after the start.');
      return;
    }

    const headers = this.startRequest();
    if (!headers) return;

    this.http
      .post(
        this.api,
        {
          weekday: this.weekday,
          startsAt: this.startsAt,
          endsAt: this.endsAt,
          description: this.description.trim(),
        },
        { headers },
      )
      .pipe(
        switchMap(() => {
          this.startsAt = '';
          this.endsAt = '';
          this.description = '';
          return this.http.get<{ schedule: ScheduleSlot[] }>(this.api, { headers });
        }),
        finalize(() => this.busy.set(false)),
      )
      .subscribe({
        next: ({ schedule }) => this.slots.set(schedule),
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  private startRequest() {
    if (this.busy()) return null;

    const token = this.auth.token();
    if (!token) {
      this.error.set('Sign in again to open your schedule.');
      return null;
    }

    this.error.set('');
    this.busy.set(true);
    return { Authorization: `Bearer ${token}` };
  }

  private showError(error: HttpErrorResponse): void {
    this.error.set(error.error?.message ?? 'Could not complete the schedule request.');
  }
}
