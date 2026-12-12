import { inject } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { catchError, map, of } from 'rxjs';
import { OwnerAuth } from './owner-auth';

export const ownerGuard: CanActivateFn = () => {
  const auth = inject(OwnerAuth);
  const router = inject(Router);
  const login = router.createUrlTree(['/login']);
  const token = auth.token();

  if (!token) return login;

  return auth.currentUser(token).pipe(
    map(({ user }) => {
      if (user.role === 'owner') return true;
if (user.role === 'reception') return router.createUrlTree(['/reception']);
if (user.role === 'trainer') return router.createUrlTree(['/trainer']);
      auth.clearSession();
      return login;
    }),
    catchError(() => {
      auth.clearSession();
      return of(login);
    }),
  );
};
