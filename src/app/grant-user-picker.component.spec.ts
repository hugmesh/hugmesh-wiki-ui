import { Component } from '@angular/core';
import { ComponentFixture, TestBed, fakeAsync, flush, tick } from '@angular/core/testing';
import { FormsModule } from '@angular/forms';
import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { DEBOUNCE_MS, GrantUserPickerComponent, MeshUser, byRoleThenName } from './grant-user-picker.component';

@Component({
  standalone: true,
  imports: [FormsModule, GrantUserPickerComponent],
  template: `<hug-wiki-grant-user-picker inputId="who" testId="input-who" [invalid]="bad" [(ngModel)]="who" (enterKey)="enters = enters + 1" />`,
})
class HostComponent {
  who = '';
  bad: boolean | null = null;
  enters = 0;
}

const row = (username: string, roleGroup: string, identity: string | null = `google:${username}@example.org`): MeshUser =>
  ({ username, matrixLocalpart: username, domain: 'brandx', roleGroup, subject: 'sub-' + username, identity });

describe('GrantUserPickerComponent (wiki)', () => {
  let fixture: ComponentFixture<HostComponent>;
  let http: HttpTestingController;
  let host: HostComponent;

  const input = (): HTMLInputElement => fixture.nativeElement.querySelector('input');
  const type = (text: string) => { input().value = text; input().dispatchEvent(new Event('input')); fixture.detectChanges(); };
  const key = (k: string) => { input().dispatchEvent(new KeyboardEvent('keydown', { key: k, cancelable: true })); fixture.detectChanges(); };
  const search = () => http.expectOne((r) => r.url === '/bff/user/directory/search');

  beforeEach(async () => {
    await TestBed.configureTestingModule({ imports: [HostComponent], providers: [provideHttpClient(), provideHttpClientTesting()] }).compileComponents();
    http = TestBed.inject(HttpTestingController);
    fixture = TestBed.createComponent(HostComponent);
    host = fixture.componentInstance;
    fixture.detectChanges();
  });
  afterEach(() => http.verify());

  it('keeps the id, test id and aria-invalid on the inner combobox input', () => {
    expect(input().id).toBe('who');
    expect(input().getAttribute('data-testid')).toBe('input-who');
    expect(input().getAttribute('role')).toBe('combobox');
    host.bad = true; fixture.detectChanges();
    expect(input().getAttribute('aria-invalid')).toBe('true');
  });

  it('searches nothing under two characters or for a typed provider:handle, and debounces to the last fragment', fakeAsync(() => {
    type('a'); tick(DEBOUNCE_MS + 50);
    type('google:alice@example.org'); tick(DEBOUNCE_MS + 50);
    http.expectNone((r) => r.url === '/bff/user/directory/search');
    type('al'); tick(50); type('ali'); tick(DEBOUNCE_MS + 1);
    const req = search();
    expect(req.request.params.get('q')).toBe('ali');
    expect(req.request.withCredentials).toBeTrue();
    req.flush([]);
    flush();
  }));

  it('lists senior roles first with a badge and fills the box with the provider:handle identity', fakeAsync(() => {
    type('al'); tick(DEBOUNCE_MS + 1);
    search().flush([row('zoe', 'member'), row('ann', 'admin'), row('root', 'superadmin')]);
    fixture.detectChanges();
    const options: HTMLElement[] = Array.from(fixture.nativeElement.querySelectorAll('[role=option]'));
    expect(options.map((o) => o.querySelector('.name')!.textContent)).toEqual(['root', 'ann', 'zoe']);
    expect(fixture.nativeElement.querySelector('[data-testid=picker-role-root]').textContent).toContain('Superadmin');
    options[1].dispatchEvent(new MouseEvent('mousedown', { cancelable: true }));
    fixture.detectChanges();
    expect(host.who).toBe('google:ann@example.org');
    expect(fixture.nativeElement.querySelector('[role=listbox]')).toBeNull();
    flush();
  }));

  it('offers nothing when the directory returned no identities (a caller who does not manage grants), and typing still works', fakeAsync(() => {
    type('al'); tick(DEBOUNCE_MS + 1);
    search().flush([row('alice', 'member', null)]);
    fixture.detectChanges();
    expect(fixture.nativeElement.querySelector('[role=listbox]')).toBeNull();
    expect(fixture.nativeElement.querySelector('[data-testid=picker-status]').textContent).toContain('type the subject');
    type('google:bob@example.org');
    expect(host.who).toBe('google:bob@example.org');
    flush();
  }));

  it('arrow keys move, Enter picks the highlighted one (not the parent submit), Escape closes, bare Enter is the parent submit', fakeAsync(() => {
    type('al'); tick(DEBOUNCE_MS + 1);
    search().flush([row('ann', 'member'), row('bea', 'member')]);
    key('ArrowDown'); key('ArrowDown');
    expect(input().getAttribute('aria-activedescendant')).toContain('-opt-1');
    key('Enter');
    expect(host.who).toBe('google:bea@example.org');
    expect(host.enters).toBe(0);
    type('al'); tick(DEBOUNCE_MS + 1);
    search().flush([row('ann', 'member')]);
    key('Escape');
    expect(fixture.nativeElement.querySelector('[role=listbox]')).toBeNull();
    key('Enter');
    expect(host.enters).toBe(1);
    flush();
  }));

  it('ignores a slow answer for an older fragment, and a failed lookup leaves typing working and says so', fakeAsync(() => {
    type('ali'); tick(DEBOUNCE_MS + 1);
    const first = search();
    type('alic'); tick(DEBOUNCE_MS + 1);
    const second = search();
    second.flush([row('alice', 'member')]);
    first.flush([row('ali', 'member'), row('alina', 'member')]);
    fixture.detectChanges();
    expect(fixture.nativeElement.querySelectorAll('[role=option]').length).toBe(1);
    type('alix'); tick(DEBOUNCE_MS + 1);
    search().flush('nope', { status: 429, statusText: 'Too Many Requests' });
    fixture.detectChanges();
    expect(fixture.nativeElement.querySelector('[role=listbox]')).toBeNull();
    expect(fixture.nativeElement.querySelector('[data-testid=picker-status]').textContent).toContain('type the subject');
    flush();
  }));

  it('orders senior roles first, then A to Z, and treats an unknown tier as a member', () => {
    const rows = [row('zoe', 'member'), row('ann', 'member'), row('max', 'moderator'), row('root', 'superadmin'), row('odd', 'weird')];
    expect(rows.sort(byRoleThenName).map((u) => u.username)).toEqual(['root', 'max', 'ann', 'odd', 'zoe']);
  });
});
