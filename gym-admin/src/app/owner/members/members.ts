import { HttpClient, HttpErrorResponse, HttpParams } from '@angular/common/http';
import { Component, inject, input, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { finalize } from 'rxjs';
import { OwnerAuth } from '../../auth/owner-auth';

type MembershipStatus = 'active' | 'expiring_soon' | 'expired' | 'no_package' | 'inactive';

interface Member {
  id: string;
  fullName: string;
  phone: string;
  planName: string | null;
  expiresOn: string | null;
  paidThrough: string | null;
  daysRemaining: number | null;
  status: MembershipStatus;
}

interface MemberPage {
  members: Member[];
  page: number;
  hasMore: boolean;
}

@Component({
  selector: 'app-owner-members',
  imports: [FormsModule, RouterLink],
  templateUrl: './members.html',
  styleUrl: './members.css',
})
export class Members implements OnInit {
  private readonly http = inject(HttpClient);
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);

  private appliedSearch = '';
  private appliedStatus: MembershipStatus | 'all' = 'all';

  search = '';
  status: MembershipStatus | 'all' = 'all';

  readonly result = signal<MemberPage | null>(null);
  readonly loading = signal(false);
  readonly error = signal('');

  readonly statusLabels: Record<MembershipStatus, string> = {
    active: 'Active',
    expiring_soon: 'Expiring soon',
    expired: 'Expired',
    no_package: 'No package',
    inactive: 'Inactive',
  };
  readonly showReceiptLinks = input(true);
  readonly showSaleLinks = input(false);
  private pendingRegistrationPhone: string | null = null;

  showRegisteredMember(phone: string): void {
    if (this.loading()) {
      this.pendingRegistrationPhone = phone;
      return;
    }

    this.search = phone;
    this.status = 'all';
    this.applyFilters();
  }
  ngOnInit(): void {
    this.applyFilters();
  }

  applyFilters(): void {
    if (this.loading()) return;

    this.appliedSearch = this.search.trim();
    this.appliedStatus = this.status;
    this.result.set(null);
    this.loadPage(1);
  }

  loadPage(page: number): void {
    if (page < 1 || this.loading()) return;

    const token = this.auth.token();

    if (!token) {
      void this.router.navigateByUrl('/login');
      return;
    }

    const params = new HttpParams()
      .set('search', this.appliedSearch)
      .set('status', this.appliedStatus)
      .set('page', page);

    this.loading.set(true);
    this.error.set('');

    this.http
      .get<MemberPage>('/api/members', {
        params,
        headers: { Authorization: `Bearer ${token}` },
      })
      .pipe(
        finalize(() => {
          this.loading.set(false);

          if (this.pendingRegistrationPhone !== null) {
            const phone = this.pendingRegistrationPhone;
            this.pendingRegistrationPhone = null;
            this.showRegisteredMember(phone);
          }
        }),
      )
      .subscribe({
        next: (result) => this.result.set(result),
        error: (error: HttpErrorResponse) => {
          if (error.status === 401 || error.status === 403) {
            this.auth.clearSession();
            void this.router.navigateByUrl('/login');
            return;
          }

          this.error.set(error.error?.message ?? 'Could not load members. Try again.');
        },
      });
  }
}
