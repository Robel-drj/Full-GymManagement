import { Component, inject } from '@angular/core';
import { Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { OwnerAuth } from '../../auth/owner-auth';

@Component({
  selector: 'app-owner-layout',
  imports: [RouterLink, RouterLinkActive, RouterOutlet],
  templateUrl: './owner-layout.html',
  styleUrl: './owner-layout.css',
})
export class OwnerLayout {
  private readonly auth = inject(OwnerAuth);
  readonly user = this.auth.user;
  private readonly router = inject(Router);

  signOut(): void {
    this.auth.clearSession();
    void this.router.navigateByUrl('/login');
  }
}
