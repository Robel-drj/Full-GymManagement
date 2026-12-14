import { CurrencyPipe } from '@angular/common';
import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { Router } from '@angular/router';
import { finalize } from 'rxjs';
import { OwnerAuth } from '../../auth/owner-auth';

interface ReceptionPlan {
  id: string;
  name: string;
  durationDays: number;
  priceMinor: number;
  description: string;
  benefits: string[];
}

@Component({
  selector: 'app-reception-plans',
  imports: [CurrencyPipe],
  templateUrl: './reception-plans.html',
  styleUrl: './reception-plans.css',
})
export class ReceptionPlans implements OnInit {
  private readonly http = inject(HttpClient);
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);

  readonly plans = signal<ReceptionPlan[] | null>(null);
  readonly loading = signal(false);
  readonly error = signal('');

  readonly benefitLabels: Record<string, string> = {
    aerobics: 'Aerobics',
    spa: 'Spa',
    clothing_store: 'Clothing store',
    trainer_support: 'Trainer support',
  };

  ngOnInit(): void {
    this.loadPlans();
  }

  loadPlans(): void {
    if (this.loading()) return;

    const token = this.auth.token();
    if (!token) {
      void this.router.navigateByUrl('/login');
      return;
    }

    this.loading.set(true);
    this.error.set('');

    this.http
      .get<{ plans: ReceptionPlan[] }>('/api/members/available-plans', {
        headers: { Authorization: `Bearer ${token}` },
      })
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: ({ plans }) => this.plans.set(plans),
        error: (error: HttpErrorResponse) => {
          if (error.status === 401) {
            this.auth.clearSession();
            void this.router.navigateByUrl('/login');
            return;
          }

          this.error.set(error.error?.message ?? 'Could not load membership plans.');
        },
      });
  }
}
