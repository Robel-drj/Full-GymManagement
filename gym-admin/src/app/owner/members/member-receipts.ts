import { CurrencyPipe, DatePipe } from '@angular/common';
import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { finalize } from 'rxjs';
import { OwnerAuth } from '../../auth/owner-auth';

interface Receipt {
  paymentId: string;
  planName: string;
  startsOn: string;
  expiresOn: string;
  amountMinor: number;
  method: 'cash' | 'bank_transfer' | 'online';
  transferReference: string | null;
  paidAt: string;
  recordedByName: string | null;
}

interface ReceiptPage {
  member: { id: string; fullName: string; phone: string };
  currency: string;
  receipts: Receipt[];
  page: number;
  hasMore: boolean;
}

@Component({
  selector: 'app-owner-member-receipts',
  imports: [RouterLink, CurrencyPipe, DatePipe],
  templateUrl: './member-receipts.html',
  styleUrl: './member-receipts.css',
})
export class MemberReceipts implements OnInit {
  private readonly http = inject(HttpClient);
  private readonly auth = inject(OwnerAuth);
  private readonly route = inject(ActivatedRoute);
  readonly backLink = this.route.snapshot.data['backLink'] ?? '/owner/members';
  readonly backLabel = this.route.snapshot.data['backLabel'] ?? 'Back to members';
  private readonly router = inject(Router);

  readonly result = signal<ReceiptPage | null>(null);
  readonly loading = signal(false);
  readonly error = signal('');

  readonly methodLabels: Record<Receipt['method'], string> = {
    cash: 'Cash',
    bank_transfer: 'Bank transfer',
    online: 'Online',
  };

  ngOnInit(): void {
    this.loadPage(1);
  }

  loadPage(page: number): void {
    if (page < 1 || this.loading()) return;

    const memberId = this.route.snapshot.paramMap.get('id');
    const token = this.auth.token();

    if (!token) {
      void this.router.navigateByUrl('/login');
      return;
    }

    if (!memberId) {
      this.error.set('Member ID is missing.');
      return;
    }

    this.loading.set(true);
    this.error.set('');

    this.http
      .get<ReceiptPage>(`/api/members/${encodeURIComponent(memberId)}/memberships`, {
        params: { page },
        headers: { Authorization: `Bearer ${token}` },
      })
      .pipe(finalize(() => this.loading.set(false)))
      .subscribe({
        next: (result) => this.result.set(result),
        error: (error: HttpErrorResponse) => {
          if (error.status === 401 || error.status === 403) {
            this.auth.clearSession();
            void this.router.navigateByUrl('/login');
            return;
          }

          this.error.set(error.error?.message ?? 'Could not load receipts. Try again.');
        },
      });
  }
}
