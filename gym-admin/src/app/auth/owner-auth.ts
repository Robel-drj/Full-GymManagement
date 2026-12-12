import { HttpClient } from '@angular/common/http';
import { inject, Injectable, signal } from '@angular/core';
import { map, tap } from 'rxjs';

interface GymUser {
  id: string;
  fullName: string;
  phone: string;
  role: string;
}

interface LoginResponse {
  token: string;
  user: GymUser;
}

@Injectable({ providedIn: 'root' })
export class OwnerAuth {
  private readonly http = inject(HttpClient);
  private readonly tokenKey = 'gym.owner.token';
  private readonly signedInUser = signal<GymUser | null>(null);

  readonly user = this.signedInUser.asReadonly();

  signIn(phone: string, password: string) {
    this.clearSession();

    return this.http.post<LoginResponse>('/api/auth/login', { phone, password }).pipe(
      map(({ token, user }) => {
        if (user.role !== 'owner' && user.role !== 'reception' && user.role !== 'trainer') {
          return null;
        }

        sessionStorage.setItem(this.tokenKey, token);
        this.signedInUser.set(user);

        return user.role;
      }),
    );
  }

  token(): string | null {
    return sessionStorage.getItem(this.tokenKey);
  }

  currentUser(token: string) {
    return this.http
      .get<{ user: GymUser }>('/api/auth/me', {
        headers: { Authorization: `Bearer ${token}` },
      })
      .pipe(tap(({ user }) => this.signedInUser.set(user)));
  }

  clearSession(): void {
    sessionStorage.removeItem(this.tokenKey);
    this.signedInUser.set(null);
  }
}
