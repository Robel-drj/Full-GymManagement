import { CurrencyPipe, DatePipe } from '@angular/common';
import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { Component, computed, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { finalize } from 'rxjs';
import { OwnerAuth } from '../../auth/owner-auth';

interface ReportPayment {
  paymentId: string;
  memberName: string;
  planName: string;
  amountMinor: number;
  method: 'cash' | 'bank_transfer' | 'online';
  paidAt: string;
}

interface PaymentReport {
  currency: string;
  from: string;
  to: string;
  totalCollectedMinor: string;
  paymentCount: number;
  dailyRevenue: { date: string; amountMinor: string }[];
  payments: ReportPayment[];
  page: number;
  hasMore: boolean;
}

@Component({
  selector: 'app-owner-reports',
  imports: [FormsModule, CurrencyPipe, DatePipe],
  templateUrl: './payment-reports.html',
  styleUrl: './payment-reports.css',
})
export class Reports implements OnInit {
  private readonly http = inject(HttpClient);
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);

  from = this.ethiopiaDate(6);
  to = this.ethiopiaDate(0);

  private appliedFrom = this.from;
  private appliedTo = this.to;

  readonly report = signal<PaymentReport | null>(null);
  readonly loading = signal(false);
  readonly error = signal('');

  readonly chart = computed(() => {
    const days = this.report()?.dailyRevenue ?? [];
    const peak = Math.max(0, ...days.map((day) => Number(day.amountMinor)));

    return days.map((day) => ({
      date: day.date,
      amountBirr: Number(day.amountMinor) / 100,
      widthPercent: peak === 0 ? 0 : (Number(day.amountMinor) / peak) * 100,
    }));
  });

  readonly methodLabels: Record<ReportPayment['method'], string> = {
    cash: 'Cash',
    bank_transfer: 'Bank transfer',
    online: 'Online',
  };

  ngOnInit(): void {
    this.applyDates();
  }

  applyDates(): void {
    if (this.loading()) return;

    if (!this.from || !this.to || this.from > this.to) {
      this.error.set('Choose a start date and an end date in order.');
      return;
    }

    this.appliedFrom = this.from;
    this.appliedTo = this.to;
    this.report.set(null);
    this.loadPage(1);
  }

  loadPage(page: number): void {
    if (page < 1 || this.loading()) return;

    const token = this.auth.token();

    if (!token) {
      void this.router.navigateByUrl('/login');
      return;
    }

    this.loading.set(true);
    this.error.set('');

    this.http
      .get<PaymentReport>('/api/owner/reports/payments', {
        headers: { Authorization: `Bearer ${token}` },
        params: { from: this.appliedFrom, to: this.appliedTo, page },
      })
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: (report) => this.report.set(report),
        error: (error: HttpErrorResponse) => {
          if (error.status === 401 || error.status === 403) {
            this.auth.clearSession();
            void this.router.navigateByUrl('/login');
            return;
          }

          this.error.set(error.error?.message ?? 'Could not load the payment report.');
        },
      });
  }

  toBirr(amountMinor: string): number {
    return Number(amountMinor) / 100;
  }

  private ethiopiaDate(daysAgo: number): string {
    const ethiopiaTime = Date.now() + 3 * 60 * 60_000;
    return new Date(ethiopiaTime - daysAgo * 86_400_000).toISOString().slice(0, 10);
  }
}
