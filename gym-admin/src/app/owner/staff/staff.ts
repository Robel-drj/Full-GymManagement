import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { finalize } from 'rxjs';
import { OwnerAuth } from '../../auth/owner-auth';

type StaffRole = 'reception' | 'trainer';

interface StaffMember {
  id: string;
  fullName: string;
  phone: string;
  role: StaffRole;
  isActive: boolean;
}

@Component({
  selector: 'app-owner-staff',
  imports: [FormsModule],
  templateUrl: './staff.html',
  styleUrl: './staff.css',
})
export class Staff implements OnInit {
  private readonly http = inject(HttpClient);
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);
  private readonly api = '/api/owner/staff';

  readonly staff = signal<StaffMember[]>([]);
  readonly busy = signal(false);
  readonly loaded = signal(false);
  readonly error = signal('');
  readonly notice = signal('');

  fullName = '';
  phone = '';
  password = '';
  role: StaffRole = 'reception';

  ngOnInit(): void {
    this.loadStaff();
  }

  loadStaff(): void {
    const options = this.beginRequest();
    if (!options) return;

    this.http
      .get<{ staff: StaffMember[] }>(this.api, options)
      .pipe(finalize(() => this.busy.set(false)))
      .subscribe({
        next: ({ staff }) => {
          this.staff.set(staff);
          this.loaded.set(true);
        },
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  createStaff(): void {
    const options = this.beginRequest();
    if (!options) return;

    const body = {
      fullName: this.fullName.trim(),
      phone: this.phone.trim(),
      password: this.password,
      role: this.role,
    };

    this.http
      .post<{ staffMember: StaffMember }>(this.api, body, options)
      .pipe(finalize(() => this.busy.set(false)))
      .subscribe({
        next: ({ staffMember }) => {
          this.staff.update((rows) =>
            [...rows, staffMember].sort((a, b) => a.fullName.localeCompare(b.fullName)),
          );
          this.fullName = '';
          this.phone = '';
          this.password = '';
          this.role = 'reception';
          this.notice.set('Staff account created.');
        },
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  toggleStatus(member: StaffMember): void {
    const options = this.beginRequest();
    if (!options) return;

    this.http
      .patch<{ staffMember: StaffMember }>(
        `${this.api}/${member.id}/status`,
        { isActive: !member.isActive },
        options,
      )
      .pipe(finalize(() => this.busy.set(false)))
      .subscribe({
        next: ({ staffMember }) => {
          this.staff.update((rows) =>
            rows.map((row) => (row.id === staffMember.id ? staffMember : row)),
          );
          this.notice.set(staffMember.isActive ? 'Account enabled.' : 'Account disabled.');
        },
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  private beginRequest() {
    if (this.busy()) return null;

    const token = this.auth.token();
    if (!token) {
      void this.router.navigateByUrl('/login');
      return null;
    }

    this.busy.set(true);
    this.error.set('');
    this.notice.set('');

    return { headers: { Authorization: `Bearer ${token}` } };
  }

  private showError(error: HttpErrorResponse): void {
    if (error.status === 401 || error.status === 403) {
      this.auth.clearSession();
      void this.router.navigateByUrl('/login');
      return;
    }

    this.error.set(error.error?.message ?? 'Could not complete the staff request. Try again.');
  }
}
