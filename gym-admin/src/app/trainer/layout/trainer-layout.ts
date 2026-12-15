import { Component, inject } from '@angular/core';
import { Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { OwnerAuth } from '../../auth/owner-auth';

@Component({
  selector: 'app-trainer-layout',
  imports: [RouterLink, RouterLinkActive, RouterOutlet],
  templateUrl: './trainer-layout.html',
  styleUrl: './trainer-layout.css',
})
export class TrainerLayout {
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);

  readonly user = this.auth.user;

  signOut(): void {
    this.auth.clearSession();
    void this.router.navigateByUrl('/login');
  }
}
