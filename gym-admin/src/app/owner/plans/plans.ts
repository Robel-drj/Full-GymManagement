import { CurrencyPipe } from '@angular/common';
import { HttpClient, HttpErrorResponse } from '@angular/common/http';
import { Component, inject, OnInit, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { finalize } from 'rxjs';
import { OwnerAuth } from '../../auth/owner-auth';

interface Plan {
  id: string;
  name: string;
  durationDays: number;
  priceMinor: number;
  isActive: boolean;
  description: string;
  benefits: string[];
}

@Component({
  selector: 'app-owner-plans',
  imports: [FormsModule, CurrencyPipe],
  templateUrl: './membership-plans.html',
  styleUrl: './membership-plans.css',
})
export class Plans implements OnInit {
  private readonly http = inject(HttpClient);
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);
  private readonly api = '/api/owner/plans';

  readonly plans = signal<Plan[]>([]);
  readonly busy = signal(false);
  readonly loaded = signal(false);
  readonly error = signal('');
  readonly notice = signal('');

  editingId: string | null = null;
  name = '';
  durationDays: number | null = null;
  priceBirr = '';
  description = '';
  selectedBenefits: string[] = [];

  readonly benefitOptions = [
    { id: 'aerobics', label: 'Aerobics' },
    { id: 'spa', label: 'Spa' },
    { id: 'clothing_store', label: 'Clothing store' },
    { id: 'trainer_support', label: 'Trainer support' },
  ];

  setBenefit(id: string, checked: boolean): void {
    this.selectedBenefits = checked
      ? [...new Set([...this.selectedBenefits, id])]
      : this.selectedBenefits.filter((item) => item !== id);
  }
  ngOnInit(): void {
    this.loadPlans();
  }

  loadPlans(): void {
    const options = this.requestOptions();
    if (!options || this.busy()) return;

    this.busy.set(true);
    this.error.set('');

    this.http
      .get<{ plans: Plan[] }>(this.api, options)
      .pipe(finalize(() => this.busy.set(false)))
      .subscribe({
        next: ({ plans }) => {
          this.plans.set(plans);
          this.loaded.set(true);
        },
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  edit(plan: Plan): void {
    this.editingId = plan.id;
    this.name = plan.name;
    this.durationDays = plan.durationDays;
    this.priceBirr = (plan.priceMinor / 100).toFixed(2);
    this.error.set('');
    this.notice.set('');
    this.description = plan.description;
    this.selectedBenefits = [...plan.benefits];
  }

  resetForm(): void {
    this.editingId = null;
    this.name = '';
    this.durationDays = null;
    this.priceBirr = '';
    this.description = '';
    this.selectedBenefits = [];
  }

  save(): void {
    if (this.busy()) return;

    this.error.set('');
    this.notice.set('');

    const name = this.name.trim();
    const durationDays = this.durationDays;
    const price = /^(\d{1,8})(?:\.(\d{1,2}))?$/.exec(this.priceBirr.trim());

    if (
      name.length < 2 ||
      name.length > 120 ||
      durationDays === null ||
      !Number.isInteger(durationDays) ||
      durationDays < 1 ||
      durationDays > 730 ||
      !price
    ) {
      this.error.set(
        'Enter a package name, 1–730 days, and a price with up to two decimal places.',
      );
      return;
    }

    const priceMinor = Number(price[1]) * 100 + Number((price[2] ?? '').padEnd(2, '0'));

    if (priceMinor < 1 || priceMinor > 2147483647) {
      this.error.set('Enter a price between 0.01 and 21,474,836.47 ETB.');
      return;
    }

    const options = this.requestOptions();
    if (!options) return;
const body = {
  name,
  durationDays,
  priceMinor,
  description: this.description.trim(),
  benefits: this.selectedBenefits,
};
    const editingId = this.editingId;
    const request = editingId
      ? this.http.put<{ plan: Plan }>(`${this.api}/${editingId}`, body, options)
      : this.http.post<{ plan: Plan }>(this.api, body, options);

    this.busy.set(true);

    request.pipe(finalize(() => this.busy.set(false))).subscribe({
      next: ({ plan }) => {
        this.updateList(plan);
        this.resetForm();
        this.notice.set(editingId ? 'Package updated.' : 'Package created.');
      },
      error: (error: HttpErrorResponse) => this.showError(error),
    });
  }

  toggleStatus(plan: Plan): void {
    const options = this.requestOptions();
    if (!options || this.busy()) return;

    this.busy.set(true);
    this.error.set('');
    this.notice.set('');

    this.http
      .patch<{ plan: Plan }>(`${this.api}/${plan.id}/status`, { isActive: !plan.isActive }, options)
      .pipe(finalize(() => this.busy.set(false)))
      .subscribe({
        next: ({ plan: updated }) => {
          this.updateList(updated);
          this.notice.set(updated.isActive ? 'Package reactivated.' : 'Package deactivated.');
        },
        error: (error: HttpErrorResponse) => this.showError(error),
      });
  }

  private updateList(plan: Plan): void {
    this.plans.update((current) =>
      [...current.filter((item) => item.id !== plan.id), plan].sort(
        (a, b) =>
          Number(b.isActive) - Number(a.isActive) ||
          a.durationDays - b.durationDays ||
          a.name.localeCompare(b.name),
      ),
    );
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

    this.error.set(error.error?.message ?? 'Could not complete the package request. Try again.');
  }
}
