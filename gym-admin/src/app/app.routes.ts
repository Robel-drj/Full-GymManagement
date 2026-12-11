import { Routes } from '@angular/router';
import { Login } from './auth/login';
import { ownerGuard } from './auth/owner.guard';
import { Dashboard } from './owner/dashboard/dashboard';
import { OwnerLayout } from './owner/layouts/owner-layout';
import { OwnerPlaceholder } from './owner/layouts/owner-placeholder';

import { Plans } from './owner/plans/plans';
import { Staff } from './owner/staff/staff';
import { Members } from './owner/members/members';
import { MemberReceipts } from './owner/members/member-receipts';
import { receptionGuard } from './auth/reception.guard';
import { Reception } from './reception/reception';
import { Reports } from './owner/reports/reports';
import { ReceptionLayout } from './reception/layout/reception-layout';
import { PackageSale } from './reception/packkage-sale/package-sale';
export const routes: Routes = [
  { path: '', pathMatch: 'full', redirectTo: 'login' },
  { path: 'login', component: Login },
  {
    path: 'owner',
    component: OwnerLayout,
    canActivateChild: [ownerGuard],
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'dashboard' },
      { path: 'dashboard', component: Dashboard },
      { path: 'members', component: Members, data: { title: 'Members' } },
      { path: 'membership-plans', component: Plans },
      { path: 'staff', component: Staff, data: { title: 'Staff accounts' } },
      { path: 'members/:id/receipts', component: MemberReceipts },
      { path: 'reports', component: Reports },
    ],
  },
  {
    path: 'reception',
    component: ReceptionLayout,
    canActivateChild: [receptionGuard],
    children: [
      { path: '', pathMatch: 'full', component: Reception },
      { path: 'members/:id/package', component: PackageSale },
      {
        path: 'members/:id/receipts',
        component: MemberReceipts,
        data: { backLink: '/reception', backLabel: 'Back to reception' },
      },
    ],
  },
  { path: '**', redirectTo: 'login' },
];
