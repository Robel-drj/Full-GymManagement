import { Component, inject } from '@angular/core';
import { Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { OwnerAuth } from '../../auth/owner-auth';

@Component({
  selector: 'app-reception-layout',
  imports: [RouterLink, RouterLinkActive, RouterOutlet],
  templateUrl: './reception-layout.html',
  styleUrl: './reception-layout.css',
})
export class ReceptionLayout {
  private readonly auth = inject(OwnerAuth);
  private readonly router = inject(Router);

  readonly user = this.auth.user;
  goToSection(event: MouseEvent, id: 'register-member' | 'member-roster'): void {
    event.preventDefault();
    document.getElementById(id)?.scrollIntoView({ block: 'start' });
  }
  signOut(): void {
    this.auth.clearSession();
    void this.router.navigateByUrl('/login');
  }
}
