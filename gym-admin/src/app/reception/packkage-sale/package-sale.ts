import { CurrencyPipe } from '@angular/common';
import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { finalize } from 'rxjs';
import { OwnerAuth } from '../../auth/owner-auth';

interface Plan {
  id: string;
  name: string;
  durationDays: number;
  priceMinor: number;
}

interface SaleReceipt {
  paymentId: string;
  planName: string;
  amountMinor: number;
  startsOn: string;
  expiresOn: string;
}

interface SaleRequest {
  planId: string;
  requestId: string;
  method: 'cash' | 'bank_transfer';
  transferReference?: string;
}

@Component({
  selector: 'app-package-sale',
  imports: [FormsModule, RouterLink, CurrencyPipe],
  templateUrl: './package-sale.html',
  styleUrl: './package-sale.css',
})
export class PackageSale implements OnInit {
  private readonly http = inject(HttpClient);
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);
  private readonly route = inject(ActivatedRoute);
  readonly backLink = this.route.snapshot.data['backLink'] ?? '/reception/members';
  private readonly memberId = this.route.snapshot.paramMap.get('id') ?? '';
  private readonly pendingKey = `gym.reception.sale.${this.auth.user()?.id}.${this.memberId}`;

  readonly memberName = this.route.snapshot.queryParamMap.get('name') ?? 'Member';
  readonly plans = signal<Plan[]>([]);
  readonly receipt = signal<SaleReceipt | null>(null);
  readonly pending = signal<SaleRequest | null>(null);
  readonly loading = signal(false);
  readonly saving = signal(false);
  readonly error = signal('');

  planId = '';
  method: SaleRequest['method'] = 'cash';
  transferReference = '';

  ngOnInit(): void {
    const saved = sessionStorage.getItem(this.pendingKey);

    if (saved) {
      this.pending.set(JSON.parse(saved) as SaleRequest);
    }

    this.loadPlans();
  }

  loadPlans(): void {
    if (this.loading()) return;

    const options = this.requestOptions();
    if (!options) return;

    this.loading.set(true);
    this.error.set('');

    this.http
      .get<{ plans: Plan[] }>('/api/members/available-plans', options)
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: ({ plans }) => this.plans.set(plans),
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  recordPayment(): void {
    if (this.saving() || this.receipt()) return;

    const options = this.requestOptions();
    if (!options) return;

    let body = this.pending();

    if (!body) {
      const reference = this.transferReference.trim();

      if (!this.plans().some((plan) => plan.id === this.planId)) {
        this.error.set('Choose an active package.');
        return;
      }

      if (this.method === 'bank_transfer' && !reference) {
        this.error.set('Enter the bank transfer reference.');
        return;
      }

      body = {
        planId: this.planId,
        requestId: crypto.randomUUID(),
        method: this.method,
        ...(this.method === 'bank_transfer' && { transferReference: reference }),
      };

      sessionStorage.setItem(this.pendingKey, JSON.stringify(body));
      this.pending.set(body);
    }

    this.saving.set(true);
    this.error.set('');

    this.http
      .post<{ receipt: SaleReceipt }>(
        `/api/members/${encodeURIComponent(this.memberId)}/memberships`,
        body,
        options,
      )
      .pipe(finalize(() => this.saving.set(false)))
      .subscribe({
        next: ({ receipt }) => {
          this.clearPending();
          this.receipt.set(receipt);
        },
        error: (error: HttpErrorResponse) => {
          if ([400, 404, 409].includes(error.status)) {
            this.clearPending();
          }

          this.showError(error);
        },
      });
  }

  private clearPending(): void {
    sessionStorage.removeItem(this.pendingKey);
    this.pending.set(null);
  }

  private requestOptions() {
    const token = this.auth.token();

    if (!token) {
      void this.router.navigateByUrl('/login');
      return null;
    }

    return { headers: { Authorization: `Bearer ${token}` } };
  }

  private showError(error: HttpErrorResponse): void {
    if (error.status === 401 || error.status === 403) {
      this.auth.clearSession();
      void this.router.navigateByUrl('/login');
      return;
    }

    this.error.set(
      this.pending()
        ? 'Payment result is unknown. Use Retry payment to check the same submission.'
        : (error.error?.message ?? 'Could not complete the request. Try again.'),
    );
  }
}
