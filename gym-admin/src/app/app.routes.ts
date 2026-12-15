import { Routes } from '@angular/router';
import { Login } from './auth/login';
import { ownerGuard } from './auth/owner.guard';
import { Dashboard } from './owner/dashboard/dashboard';
import { TrainerSchedule } from './trainer/schedule/trainer-schedule';
import { OwnerLayout } from './owner/layouts/owner-layout';
import { OwnerPlaceholder } from './owner/layouts/owner-placeholder';
import { ReceptionDashboard } from './reception/dashboard/reception-dashboard';
import { Plans } from './owner/plans/plans';
import { Staff } from './owner/staff/staff';
import { Members } from './owner/members/members';
import { MemberReceipts } from './owner/members/member-receipts';
import { receptionGuard } from './auth/reception.guard';
import { Reception } from './reception/reception';
import { Reports } from './owner/reports/reports';
import { ReceptionLayout } from './reception/layout/reception-layout';
import { PackageSale } from './reception/packkage-sale/package-sale';
import { trainerGuard } from './auth/trainer.guard';
import { Trainer } from './trainer/trainer';
import { TrainerLayout } from './trainer/layout/trainer-layout';
import { Events } from './trainer/events/events';
import { TrainerMessages } from './trainer/messages/trainer-messages';
import { TrainerDashboard } from './trainer/dashboard/trainer-dashboard';
import { ReceptionPlans } from './owner/plans/reception-plans';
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
      {
        path: 'members/register',
        component: Reception,
        data: { section: 'register', workspaceTitle: 'Member registration' },
      },
      {
        path: 'members/:id/package',
        component: PackageSale,
        data: { backLink: '/owner/members' },
      },
      {
        path: 'members',
        component: Members,
        data: { title: 'Members', ownerMemberActions: true },
      },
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
      { path: 'plans', component: ReceptionPlans },
      { path: '', pathMatch: 'full', redirectTo: 'dashboard' },
      { path: 'dashboard', component: ReceptionDashboard },
      { path: 'register', component: Reception, data: { section: 'register' } },
      { path: 'members', component: Reception, data: { section: 'members' } },
    ],
  },
  {
    path: 'trainer',
    component: TrainerLayout,
    canActivateChild: [trainerGuard],
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'posts' },
      { path: 'posts', component: Trainer },
      { path: 'events', component: Events },
      { path: 'messages', component: TrainerMessages },
      { path: 'schedule', component: TrainerSchedule },
      { path: '', pathMatch: 'full', redirectTo: 'dashboard' },
      { path: 'dashboard', component: TrainerDashboard },
    ],
  },
  { path: '**', redirectTo: 'login' },
];
