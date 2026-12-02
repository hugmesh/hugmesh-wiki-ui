import { CommonModule } from '@angular/common';
import { HttpClient } from '@angular/common/http';
import { Component, EventEmitter, Input, OnDestroy, Output, forwardRef, inject, signal } from '@angular/core';
import { ControlValueAccessor, NG_VALUE_ACCESSOR } from '@angular/forms';

/** The shortest typed fragment that searches (the server enforces the same floor). */
export const MIN_QUERY = 2;
/** Quiet time after the last keystroke before a lookup is sent. */
export const DEBOUNCE_MS = 200;

/** One row of the member directory (GET /bff/user/directory/search). */
export interface MeshUser {
  username: string;
  matrixLocalpart: string | null;
  domain: string | null;
  roleGroup: string;
  /** The Casdoor subject id; present ONLY when the caller manages grants. */
  subject?: string | null;
  /** provider:handle, what this screen's grants key on; present ONLY when the caller manages grants. */
  identity?: string | null;
}

const ROLE_RANK = ['superadmin', 'admin', 'moderator', 'member'];
const ROLE_LABEL: Record<string, string> = { superadmin: 'Superadmin', admin: 'Admin', moderator: 'Moderator' };

/** Senior roles first, then A to Z. */
export function byRoleThenName(a: MeshUser, b: MeshUser): number {
  const rank = (u: MeshUser) => {
    const i = ROLE_RANK.indexOf(u.roleGroup);
    return i < 0 ? ROLE_RANK.length - 1 : i;
  };
  return rank(a) - rank(b) || a.username.localeCompare(b.username, undefined, { sensitivity: 'base' });
}

/**
 * A type-to-find box for the "User subject" of a grant: as someone types a name it offers mesh users from the member
 * directory (their own domain; every domain for a superadmin), senior roles first with a role badge, and choosing one
 * fills the box with that person's {@code provider:handle} identity, which is what the grant rule keys on.
 *
 * The directory returns the identity ONLY to callers who manage grants, so anyone else sees no suggestions and
 * simply types the subject as before: the list is a convenience, never a gate. A pasted or typed identity always
 * works. ControlValueAccessor, so a template swaps its input for this element and keeps {@code ngModel}. ARIA combobox
 * pattern: the input owns focus; the list is a listbox; Up/Down move, Enter picks, Escape closes; Enter with nothing
 * highlighted is emitted as {@link enterKey} so the parent's own submit still runs.
 */
@Component({
  selector: 'hug-wiki-grant-user-picker',
  standalone: true,
  imports: [CommonModule],
  providers: [{ provide: NG_VALUE_ACCESSOR, useExisting: forwardRef(() => GrantUserPickerComponent), multi: true }],
  styles: [`
    :host { position: relative; display: block; min-width: 0; }
    input { width: 100%; min-width: 0; box-sizing: border-box; }
    .results { position: absolute; z-index: 20; left: 0; right: 0; margin: 2px 0 0; padding: 0; list-style: none;
      max-height: 14rem; overflow-y: auto; background: var(--hug-bg-1, #fff); color: var(--hug-fg, #111);
      border: 1px solid var(--hug-border, #888); border-radius: 6px; box-shadow: 0 4px 14px rgba(0,0,0,.25); }
    .results li { display: flex; gap: .5rem; align-items: baseline; padding: .4rem .6rem; cursor: pointer; }
    .results li.active, .results li:hover { background: var(--hug-accent-bg, #dde8ff); }
    .badge { font-size: .75em; padding: 0 .4rem; border-radius: 999px; border: 1px solid currentColor; opacity: .85; }
    .identity { margin-left: auto; opacity: .65; font-size: .8em; overflow-wrap: anywhere; }
    .sr { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
  `],
  template: `
    <input type="text" [id]="inputId" [attr.data-testid]="testId" [placeholder]="placeholder"
           role="combobox" aria-autocomplete="list" autocomplete="off" autocapitalize="off" spellcheck="false"
           [attr.aria-expanded]="showList()" [attr.aria-controls]="listId"
           [attr.aria-activedescendant]="active() >= 0 ? optionId(active()) : null"
           [attr.aria-describedby]="describedBy || null" [attr.aria-invalid]="invalid" [disabled]="disabled()"
           [value]="value()" (input)="onInput($any($event.target).value)" (keydown)="onKey($event)" (blur)="onBlur()" />
    <ul *ngIf="showList()" class="results" role="listbox" [id]="listId" data-testid="picker-results">
      <li *ngFor="let u of results(); let i = index" role="option" [id]="optionId(i)" [class.active]="i === active()"
          [attr.aria-selected]="i === active()" [attr.data-testid]="'picker-option-' + u.username" (mousedown)="pick(u, $event)">
        <span class="name">{{ u.username }}</span>
        <span class="badge" *ngIf="roleLabel(u) as label" [attr.data-testid]="'picker-role-' + u.username">{{ label }}</span>
        <span class="identity">{{ u.identity }}</span>
      </li>
    </ul>
    <span class="sr" role="status" aria-live="polite" data-testid="picker-status">{{ status() }}</span>
  `,
})
export class GrantUserPickerComponent implements ControlValueAccessor, OnDestroy {
  private static nextId = 0;

  @Input() inputId = '';
  @Input() testId: string | null = null;
  @Input() placeholder = '';
  @Input() describedBy: string | null = '';
  /** Forwarded to the inner input's aria-invalid. */
  @Input() invalid: boolean | null = null;
  /** Fired when Enter is pressed and no option is highlighted: the parent's own submit. */
  @Output() enterKey = new EventEmitter<void>();

  private readonly http = inject(HttpClient);
  private readonly uid = GrantUserPickerComponent.nextId++;

  readonly value = signal('');
  readonly results = signal<MeshUser[]>([]);
  readonly active = signal(-1);
  readonly open = signal(false);
  readonly status = signal('');
  readonly disabled = signal(false);

  private timer: ReturnType<typeof setTimeout> | null = null;
  private seq = 0;
  private onChange: (v: string) => void = () => {};
  private onTouched: () => void = () => {};

  get listId(): string { return `hug-wiki-grant-user-picker-${this.uid}`; }
  optionId(i: number): string { return `${this.listId}-opt-${i}`; }
  showList(): boolean { return this.open() && this.results().length > 0; }
  roleLabel(u: MeshUser): string | null { return ROLE_LABEL[u.roleGroup] ?? null; }

  ngOnDestroy(): void { this.cancel(); }

  // ── ControlValueAccessor ──
  writeValue(v: string | null): void { this.value.set(v ?? ''); }
  registerOnChange(fn: (v: string) => void): void { this.onChange = fn; }
  registerOnTouched(fn: () => void): void { this.onTouched = fn; }
  setDisabledState(d: boolean): void { this.disabled.set(d); if (d) this.close(); }

  onInput(text: string): void {
    this.value.set(text);
    this.onChange(text);
    this.cancel();
    const frag = text.trim();
    // a typed identity (provider:handle) is already what a grant keys on: nothing to look up
    if (frag.length < MIN_QUERY || frag.includes(':')) { this.close(); this.status.set(''); return; }
    const mine = ++this.seq;
    this.timer = setTimeout(() => this.lookup(frag, mine), DEBOUNCE_MS);
  }

  onKey(ev: KeyboardEvent): void {
    const n = this.results().length;
    if (ev.key === 'ArrowDown' && this.showList()) { ev.preventDefault(); this.active.set((this.active() + 1) % n); }
    else if (ev.key === 'ArrowUp' && this.showList()) { ev.preventDefault(); this.active.set((this.active() - 1 + n) % n); }
    else if (ev.key === 'Escape' && this.open()) { ev.preventDefault(); this.close(); }
    else if (ev.key === 'Enter') {
      if (this.showList() && this.active() >= 0) { ev.preventDefault(); this.pick(this.results()[this.active()]); }
      else { this.enterKey.emit(); }
    }
  }

  onBlur(): void { this.onTouched(); this.close(); }

  pick(u: MeshUser, ev?: Event): void {
    ev?.preventDefault();   // keep focus in the box (a mousedown would blur it first)
    const chosen = u.identity ?? '';
    this.value.set(chosen);
    this.onChange(chosen);
    this.close();
    this.status.set(`${u.username} selected`);
  }

  private lookup(frag: string, mine: number): void {
    this.http.get<MeshUser[]>('/bff/user/directory/search', { params: { q: frag, limit: '8' }, withCredentials: true }).subscribe({
      next: (rows) => {
        if (mine !== this.seq) return;   // a newer keystroke owns the list
        // only people the directory gave an identity for (it does so only to callers who manage grants)
        const usable = [...(rows ?? [])].filter((r) => !!r.username && !!r.identity).sort(byRoleThenName);
        this.results.set(usable);
        this.active.set(-1);
        this.open.set(usable.length > 0);
        this.status.set(usable.length ? `${usable.length} people found` : 'No suggestions; type the subject');
      },
      error: () => {
        if (mine !== this.seq) return;
        this.close();
        this.status.set('Could not look people up; type the subject');
      },
    });
  }

  private cancel(): void { if (this.timer) { clearTimeout(this.timer); this.timer = null; } }
  private close(): void { this.open.set(false); this.active.set(-1); }
}
