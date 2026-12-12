import { HttpErrorResponse } from '@angular/common/http';
import { Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { finalize } from 'rxjs';
import { OwnerAuth } from './owner-auth';

@Component({
  selector: 'app-login',
  imports: [FormsModule],
  templateUrl: './login.html',
  styleUrls: ['./login.css'],
})
export class Login {
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);

  phone = '';
  password = '';
  readonly loading = signal(false);
  readonly error = signal('');

  submit(): void {
    if (this.loading()) return;

    this.error.set('');
    this.loading.set(true);

    this.auth
      .signIn(this.phone.trim(), this.password)
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: (role) => {
          this.password = '';

          if (role === 'owner') {
            void this.router.navigateByUrl('/owner/dashboard');
          } else if (role === 'reception') {
            void this.router.navigateByUrl('/reception');
          } else if (role === 'trainer') {
            void this.router.navigateByUrl('/trainer');
          } else {
            this.error.set('Use an owner, reception, or trainer account to sign in here.');
          }
        },
        error: (error: HttpErrorResponse) => {
          this.error.set(
            error.error?.message ?? 'Could not sign in. Check that the gym API is running.',
          );
        },
      });
  }
}
