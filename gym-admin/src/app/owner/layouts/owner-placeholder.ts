import { Component, inject } from '@angular/core';
import { ActivatedRoute } from '@angular/router';

@Component({
  selector: 'app-owner-placeholder',
  template: `<h1>{{ title }}</h1>
    <p>This page is under construction.</p>`,
})
export class OwnerPlaceholder {
  readonly title = inject(ActivatedRoute).snapshot.data['title'];
}
