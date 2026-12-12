import { cva, type VariantProps } from 'class-variance-authority';
import type { ComponentProps, ReactNode } from 'react';
import { cn } from './cn.ts';

/**
 * Una sección de una pantalla: título, una línea de ayuda y sus acciones, y el contenido con aire
 * alrededor. Agrupa con espacio, no con una caja (`fundamentos/espacio-y-composicion.md`).
 */
export function Section({
  title,
  description,
  actions,
  children,
  id,
  className,
}: {
  title: string;
  description?: ReactNode;
  actions?: ReactNode;
  children: ReactNode;
  id?: string;
  className?: string;
}) {
  const headingId = id ? `${id}-titulo` : undefined;
  return (
    <section aria-labelledby={headingId} id={id} className={cn('grid min-w-0 content-start gap-3', className)}>
      <div className="flex flex-wrap items-end gap-x-4 gap-y-2">
        <div className="grid min-w-0 flex-1 gap-0.5">
          <h2 id={headingId} className="text-lg font-bold">
            {title}
          </h2>
          {description ? <p className="text-sm text-secundario">{description}</p> : null}
        </div>
        {actions ? <div className="flex flex-wrap gap-2">{actions}</div> : null}
      </div>
      {children}
    </section>
  );
}

export const badgeVariants = cva(
  "inline-flex items-center gap-1.5 rounded-full px-2.5 py-0.5 text-xs font-semibold whitespace-nowrap before:size-1.5 before:rounded-full before:bg-current before:content-['']",
  {
    variants: {
      tone: {
        neutral: 'bg-hundido text-secundario',
        info: 'bg-info-fondo text-info',
        good: 'bg-certifica-fondo text-certifica',
        success: 'bg-exito-fondo text-exito',
        warning: 'bg-aviso-fondo text-aviso',
        danger: 'bg-error-fondo text-error',
      },
    },
    defaultVariants: { tone: 'neutral' },
  },
);

/** Estado de algo (Activo, En pausa, Falló, Borrador). Siempre con texto: el color ayuda, no explica. */
export function Badge({
  tone,
  className,
  ...props
}: ComponentProps<'span'> & VariantProps<typeof badgeVariants>) {
  return <span className={cn(badgeVariants({ tone }), className)} {...props} />;
}

/**
 * Estado vacío: qué falta, una frase de por qué importa y **la acción** que lo resuelve. Con
 * filtros puestos, dice que nada coincide y ofrece quitarlos.
 */
export function Empty({
  icon,
  title,
  children,
  action,
  className,
}: {
  icon?: ReactNode;
  title: string;
  children?: ReactNode;
  action?: ReactNode;
  className?: string;
}) {
  return (
    <div className={cn('grid justify-items-center gap-2.5 px-4 py-12 text-center', className)}>
      {icon ? (
        <span
          aria-hidden="true"
          className="grid size-13 place-items-center rounded-full bg-hundido text-secundario [&>svg]:size-6"
        >
          {icon}
        </span>
      ) : null}
      <p className="text-lg font-bold">{title}</p>
      {children ? <div className="max-w-[46ch] text-secundario">{children}</div> : null}
      {action ? <div className="mt-1.5">{action}</div> : null}
    </div>
  );
}

/**
 * Hueco de carga con la forma de lo que viene. Solo si tarda más de 300 ms (`01-principios-ux`
 * §2.9); nunca un girador en toda la pantalla.
 */
export function Skeleton({ className }: { className?: string }) {
  return (
    <span aria-hidden="true" className={cn('ui-esqueleto block h-3 rounded-[4px]', className)} />
  );
}

/** Iniciales de una persona o un negocio sobre su color fijo (texto blanco ≥ 4,5:1). */
export function Avatar({
  name,
  initials,
  color,
  size = 'md',
  className,
}: {
  name: string;
  initials: string;
  color: string;
  size?: 'sm' | 'md' | 'lg';
  className?: string;
}) {
  return (
    <span
      role="img"
      aria-label={name}
      style={{ background: color }}
      className={cn(
        'grid flex-none place-items-center rounded-full font-bold text-blanco',
        size === 'sm' && 'size-7 text-xs',
        size === 'md' && 'size-9 text-sm',
        size === 'lg' && 'size-12 text-lg',
        className,
      )}
    >
      <span aria-hidden="true">{initials}</span>
    </span>
  );
}

/**
 * Los pasos de un asistente (importar, crear un formulario): dónde estoy, qué ya hice y cuántos
 * faltan. Los hechos llevan su marca; el actual, `aria-current="step"`.
 */
export function Steps({ steps, current }: { steps: string[]; current: number }) {
  return (
    <ol className="flex flex-wrap gap-x-5 gap-y-2" aria-label="Pasos">
      {steps.map((step, index) => {
        const state = index < current ? 'done' : index === current ? 'current' : 'next';
        return (
          <li
            key={step}
            aria-current={state === 'current' ? 'step' : undefined}
            className={cn(
              'flex items-center gap-2 text-sm',
              state === 'current' ? 'font-semibold text-texto' : 'text-secundario',
            )}
          >
            <span
              aria-hidden="true"
              className={cn(
                'grid size-6 flex-none place-items-center rounded-full border-[1.5px] text-xs font-bold transition-colors duration-(--dur-corta)',
                state === 'done' && 'border-certifica bg-certifica text-blanco',
                state === 'current' && 'border-accion bg-accion text-blanco',
                state === 'next' && 'border-borde-campo text-secundario',
              )}
            >
              {state === 'done' ? (
                <svg viewBox="0 0 16 16" className="size-3.5 fill-none stroke-current stroke-[2.4]">
                  <path d="m3.5 8.5 3 3 6-7" strokeLinecap="round" strokeLinejoin="round" />
                </svg>
              ) : (
                index + 1
              )}
            </span>
            {step}
            <span className="sr-only">
              {state === 'done' ? ' (hecho)' : state === 'current' ? ' (paso actual)' : ''}
            </span>
          </li>
        );
      })}
    </ol>
  );
}

const usageNumber = new Intl.NumberFormat('es-EC');

/**
 * Tono de una barra de uso: normal hasta el 80 %; aviso desde el 80 % y al tope (una sede de 1 es lo
 * normal: no es un error); `pasado` solo si va por encima de lo incluido.
 */
export function usageTone(used: number, included: number): 'normal' | 'aviso' | 'pasado' {
  if (used > included) return 'pasado';
  if (included <= 0) return 'normal';
  return used / included >= 0.8 ? 'aviso' : 'normal';
}

/**
 * Lo usado de un límite: el nombre, una barra proporcional y «8.200 de 10.000» (investigación del
 * operador §6.3). Igual en la consola y en «Plan y facturación». Sin tope (`included: null`), solo
 * la cifra. El color acompaña al texto: «casi lleno», «al tope» y «por encima» lo dicen con palabras.
 */
export function UsageMeter({
  label,
  used,
  included,
  detail,
  audience = 'operator',
  className,
}: {
  label: ReactNode;
  used: number;
  included: number | null;
  /** Una línea más: «se reinicia el 1 dic», un enlace para pedir más. */
  detail?: ReactNode;
  /** Quién lo lee: la consola («sin tope en su plan») o el negocio («sin tope en tu plan»). */
  audience?: 'operator' | 'business';
  className?: string;
}) {
  const text =
    included === null
      ? `${usageNumber.format(used)} · sin tope en ${audience === 'business' ? 'tu' : 'su'} plan`
      : `${usageNumber.format(used)} de ${usageNumber.format(included)}`;
  const tone = included === null ? 'normal' : usageTone(used, included);
  const share = included === null || included <= 0 ? 100 : Math.min(100, (used / included) * 100);
  return (
    <div className={cn('grid min-w-0 gap-1', className)}>
      <div className="flex flex-wrap items-baseline justify-between gap-x-3">
        <b className="text-sm">{label}</b>
        <span className="text-sm tabular-nums">
          {text}
          {tone === 'pasado' ? (
            <b className="text-error"> · por encima</b>
          ) : tone === 'aviso' ? (
            <b className="text-aviso"> · {used >= (included ?? 0) ? 'al tope' : 'casi lleno'}</b>
          ) : null}
        </span>
      </div>
      {included === null ? null : (
        <div
          role="meter"
          aria-label={typeof label === 'string' ? label : undefined}
          aria-valuemin={0}
          aria-valuemax={included}
          aria-valuenow={Math.min(used, included)}
          aria-valuetext={text}
          className="h-2 overflow-hidden rounded-full bg-hundido"
        >
          <div
            className={cn(
              'h-full rounded-full',
              tone === 'pasado' ? 'bg-error' : tone === 'aviso' ? 'bg-aviso' : 'bg-accion',
            )}
            style={{ width: `${share}%` }}
          />
        </div>
      )}
      {detail ? <span className="text-sm text-secundario">{detail}</span> : null}
    </div>
  );
}
