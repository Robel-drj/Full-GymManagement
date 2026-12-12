import { Component, inject,signal } from '@angular/core';
import { ActivatedRoute, Router } from '@angular/router';
import { OwnerAuth } from '../auth/owner-auth';
import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { FormsModule } from '@angular/forms';
import { finalize } from 'rxjs';
import { Members } from '../owner/members/members';
@Component({
  selector: 'app-reception',
  imports: [FormsModule, Members],
  templateUrl: './reception.html',
  styleUrl: './reception.css',
})
export class Reception {
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);

  readonly user = this.auth.user;
  private readonly http = inject(HttpClient);
  readonly section = inject(ActivatedRoute).snapshot.data['section'];
  fullName = '';
  phone = '';
  password = '';
  readonly workspaceTitle = inject(ActivatedRoute).snapshot.data['workspaceTitle'] ?? 'Reception';
  readonly rosterStatus = (() => {
    const status = inject(ActivatedRoute).snapshot.queryParamMap.get('status');

    switch (status) {
      case 'expiring_soon':
      case 'expired':
      case 'no_package':
        return status;
      default:
        return 'all';
    }
  })();
  readonly registering = signal(false);
  readonly registrationError = signal('');
  readonly registrationNotice = signal('');

  registerMember(): void {
    if (this.registering()) return;

    const token = this.auth.token();

    if (!token) {
      this.signOut();
      return;
    }

    this.registering.set(true);
    this.registrationError.set('');
    this.registrationNotice.set('');

    this.http
      .post<{ member: { fullName: string; phone: string } }>(
        '/api/members',
        {
          fullName: this.fullName.trim(),
          phone: this.phone.trim(),
          password: this.password,
        },
        { headers: { Authorization: `Bearer ${token}` } },
      )
      .pipe(finalize(() => this.registering.set(false)))
      .subscribe({
        next: ({ member }) => {
          this.fullName = '';
          this.phone = '';
          this.password = '';
          this.registrationNotice.set(`${member.fullName} was registered.`);
        },
        error: (error: HttpErrorResponse) => {
          if (error.status === 401 || error.status === 403) {
            this.signOut();
            return;
          }

          this.registrationError.set(
            error.error?.message ?? 'Could not register the member. Try again.',
          );
        },
      });
  }
  signOut(): void {
    this.auth.clearSession();
    void this.router.navigateByUrl('/login');
  }
}
