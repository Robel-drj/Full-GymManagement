import { HttpClient, HttpErrorResponse, HttpParams } from '@angular/common/http';
import { Component, computed, inject, input, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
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
  readonly receiptBase = input('/owner/members');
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
  readonly passwordMember = signal<Member | null>(null);
  readonly resettingPassword = signal(false);
  readonly passwordError = signal('');
  readonly passwordNotice = signal('');

  newMemberPassword = '';
  confirmMemberPassword = '';

  openPasswordReset(member: Member): void {
    if (!this.ownerMemberActions || this.resettingPassword()) return;

    this.newMemberPassword = '';
    this.confirmMemberPassword = '';
    this.passwordError.set('');
    this.passwordNotice.set('');
    this.passwordMember.set(member);
  }

  closePasswordReset(): void {
    if (this.resettingPassword()) return;

    this.newMemberPassword = '';
    this.confirmMemberPassword = '';
    this.passwordError.set('');
    this.passwordMember.set(null);
  }

  resetMemberPassword(): void {
    const member = this.passwordMember();
    if (!this.ownerMemberActions || !member || this.resettingPassword()) return;

    const newPassword = this.newMemberPassword;
    if (newPassword.length < 8 || newPassword.length > 256) {
      this.passwordError.set('Enter a password of 8–256 characters.');
      return;
    }

    if (newPassword !== this.confirmMemberPassword) {
      this.passwordError.set('The passwords do not match.');
      return;
    }

    const token = this.auth.token();
    if (!token) {
      this.passwordError.set('Sign in as the owner again.');
      return;
    }

    this.passwordError.set('');
    this.resettingPassword.set(true);

    this.http
      .patch<void>(
        `/api/members/${encodeURIComponent(member.id)}/password`,
        { newPassword },
        { headers: { Authorization: `Bearer ${token}` } },
      )
      .pipe(finalize(() => this.resettingPassword.set(false)))
      .subscribe({
        next: () => {
          this.newMemberPassword = '';
          this.confirmMemberPassword = '';
          this.passwordMember.set(null);
          this.passwordNotice.set(`Password reset for ${member.fullName}.`);
        },
        error: (error: HttpErrorResponse) => {
          this.passwordError.set(error.error?.message ?? 'Could not reset the member password.');
        },
      });
  }
  readonly sendingReminderFor = signal<string | null>(null);
  readonly reminderNotice = signal('');
  readonly reminderError = signal('');

  sendRenewalReminder(memberId: string): void {
    if (this.sendingReminderFor()) return;

    const token = this.auth.token();

    if (!token) {
      void this.router.navigateByUrl('/login');
      return;
    }

    this.sendingReminderFor.set(memberId);
    this.reminderNotice.set('');
    this.reminderError.set('');

    this.http
      .post<{ message: string }>(
        `/api/members/${encodeURIComponent(memberId)}/renewal-reminder`,
        {},
        { headers: { Authorization: `Bearer ${token}` } },
      )
      .pipe(finalize(() => this.sendingReminderFor.set(null)))
      .subscribe({
        next: ({ message }) => this.reminderNotice.set(message),
        error: (error: HttpErrorResponse) => {
          if (error.status === 401 || error.status === 403) {
            this.auth.clearSession();
            void this.router.navigateByUrl('/login');
            return;
          }

          this.reminderError.set(error.error?.message ?? 'Could not send the renewal reminder.');
        },
      });
  }
  readonly showReceiptLinks = input(true);
  readonly showSaleLinks = input(false);
  readonly ownerMemberActions = inject(ActivatedRoute).snapshot.data['ownerMemberActions'] === true;

  readonly canSellPackages = computed(() => this.ownerMemberActions || this.showSaleLinks());

  readonly saleBase = this.ownerMemberActions ? '/owner/members' : '/reception/members';
  readonly initialStatus = input<MembershipStatus | 'all'>('all');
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
  readonly editingMember = signal<Member | null>(null);
  readonly savingMember = signal(false);
  readonly editError = signal('');

  editName = '';
  editPhone = '';

  openMemberEditor(member: Member): void {
    if (this.savingMember()) return;

    this.editName = member.fullName;
    this.editPhone = member.phone;
    this.editError.set('');
    this.editingMember.set(member);
  }

  saveMember(): void {
    const member = this.editingMember();
    const token = this.auth.token();

    if (!member || this.savingMember()) return;

    if (!token) {
      void this.router.navigateByUrl('/login');
      return;
    }

    this.savingMember.set(true);
    this.editError.set('');

    this.http
      .patch<{ member: { fullName: string; phone: string } }>(
        `/api/members/${encodeURIComponent(member.id)}`,
        { fullName: this.editName.trim(), phone: this.editPhone.trim() },
        { headers: { Authorization: `Bearer ${token}` } },
      )
      .pipe(finalize(() => this.savingMember.set(false)))
      .subscribe({
        next: ({ member: updated }) => {
          this.editingMember.set(null);
          this.showRegisteredMember(updated.phone);
        },
        error: (error: HttpErrorResponse) => {
          if (error.status === 401) {
            this.auth.clearSession();
            void this.router.navigateByUrl('/login');
            return;
          }

          this.editError.set(error.error?.message ?? 'Could not update the member.');
        },
      });
  }
  readonly updatingStatusFor = signal<string | null>(null);
  readonly memberStatusNotice = signal('');
  readonly memberStatusError = signal('');

  changeMemberStatus(member: Member): void {
    if (!this.ownerMemberActions || this.updatingStatusFor()) return;

    const token = this.auth.token();
    if (!token) {
      void this.router.navigateByUrl('/login');
      return;
    }

    const isActive = member.status === 'inactive';

    this.updatingStatusFor.set(member.id);
    this.memberStatusNotice.set('');
    this.memberStatusError.set('');

    this.http
      .patch<{ member: { fullName: string; phone: string } }>(
        `/api/members/${encodeURIComponent(member.id)}/status`,
        { isActive },
        { headers: { Authorization: `Bearer ${token}` } },
      )
      .pipe(finalize(() => this.updatingStatusFor.set(null)))
      .subscribe({
        next: ({ member: updated }) => {
          this.memberStatusNotice.set(
            isActive ? `${updated.fullName} was re-enabled.` : `${updated.fullName} was disabled.`,
          );
          this.showRegisteredMember(updated.phone);
        },
        error: (error: HttpErrorResponse) => {
          if (error.status === 401) {
            this.auth.clearSession();
            void this.router.navigateByUrl('/login');
            return;
          }

          this.memberStatusError.set(error.error?.message ?? 'Could not update the member status.');
        },
      });
  }
  ngOnInit(): void {
    this.status = this.initialStatus();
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
