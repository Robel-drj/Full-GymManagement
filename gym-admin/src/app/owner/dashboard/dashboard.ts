import { CurrencyPipe, DecimalPipe } from '@angular/common';
import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { Component, computed, inject, OnInit, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { finalize } from 'rxjs';
import { OwnerAuth } from '../../auth/owner-auth';

interface DashboardSummary {
  totalMembers: number;
  activePlans: number;
  totalCollectedMinor: string;
  currency: string;
}
interface DashboardRevenue {
  currency: string;
  dailyRevenue: { date: string; amountMinor: string }[];
}
@Component({
  selector: 'app-owner-dashboard',
  imports: [CurrencyPipe, DecimalPipe, RouterLink],
  templateUrl: './dashboard.html',
  styleUrl: './dashboard.css',
})
export class Dashboard implements OnInit {
  private readonly http = inject(HttpClient);
  private readonly auth = inject(OwnerAuth);
  readonly user = this.auth.user;
  private readonly router = inject(Router);

  readonly summary = signal<DashboardSummary | null>(null);
  readonly loading = signal(false);
  readonly error = signal('');
  readonly revenue = signal<DashboardRevenue | null>(null);
  readonly revenueLoading = signal(false);
  readonly revenueError = signal('');
  readonly revenueLine = computed(() => {
    const days = this.revenue()?.dailyRevenue ?? [];
    const amounts = days.map((day) => this.toBirr(day.amountMinor));
    const largestAmount = Math.max(0, ...amounts);

    const left = 84;
    const right = 570;
    const top = 24;
    const bottom = 150;
    const interval = largestAmount > 0 ? Math.ceil(largestAmount / 3) : 1;
    const maxValue = interval * 3;

    const points = days.map((day, index) => ({
      date: day.date,
      amount: amounts[index],
      x: left + (index / Math.max(1, days.length - 1)) * (right - left),
      y: bottom - (amounts[index] / maxValue) * (bottom - top),
    }));

    return {
      points,
      path: points.map((point) => `${point.x},${point.y}`).join(' '),
      ticks: (largestAmount === 0 ? [0] : [0, 1, 2, 3]).map((step) => ({
        amount: step * interval,
        y: bottom - (step / 3) * (bottom - top),
      })),
    };
  });
  ngOnInit(): void {
    this.loadSummary();
    this.loadRevenue(this.auth.token() ?? '');
  }

  loadSummary(): void {
    if (this.loading()) return;

    const token = this.auth.token();

    if (!token) {
      void this.router.navigateByUrl('/login');
      return;
    }

    this.loading.set(true);
    this.error.set('');

    this.http
      .get<DashboardSummary>('/api/owner/dashboard', {
        headers: { Authorization: `Bearer ${token}` },
      })
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: (summary) => this.summary.set(summary),
        error: (error: HttpErrorResponse) => {
          if (error.status === 401 || error.status === 403) {
            this.auth.clearSession();
            void this.router.navigateByUrl('/login');
            return;
          }

          this.error.set('Could not load the dashboard. Try again.');
        },
      });
  }
  private loadRevenue(token: string): void {
    if (this.revenueLoading()) return;

    const nowInEthiopia = Date.now() + 3 * 60 * 60_000;
    const to = new Date(nowInEthiopia).toISOString().slice(0, 10);
    const from = new Date(nowInEthiopia - 6 * 86_400_000).toISOString().slice(0, 10);

    this.revenueLoading.set(true);
    this.revenueError.set('');

    this.http
      .get<DashboardRevenue>('/api/owner/reports/payments', {
        params: { from, to },
        headers: { Authorization: `Bearer ${token}` },
      })
      .pipe(finalize(() => this.revenueLoading.set(false)))
      .subscribe({
        next: (data) => this.revenue.set(data),
        error: (error: HttpErrorResponse) => {
          if (error.status === 401 || error.status === 403) {
            this.auth.clearSession();
            void this.router.navigateByUrl('/login');
            return;
          }

          this.revenueError.set('Could not load revenue. Use Refresh to try again.');
        },
      });
  }

  revenueBarWidth(amountMinor: string, days: DashboardRevenue['dailyRevenue']): number {
    const peak = Math.max(0, ...days.map((day) => Number(day.amountMinor)));
    return peak === 0 ? 0 : (Number(amountMinor) / peak) * 100;
  }
  toBirr(amountMinor: string): number {
    return Number(amountMinor) / 100;
  }
}
