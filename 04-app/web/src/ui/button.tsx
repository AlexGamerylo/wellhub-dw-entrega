import { cva, type VariantProps } from 'class-variance-authority';
import type { ComponentProps } from 'react';
import { cn } from './cn.ts';

/**
 * Botón del sistema p4p (kit: botones.html, C-ACC-01). Una sola acción principal por vista; el resto,
 * secundario, suave o de texto. El color cambia al instante; solo se anima el encogido al presionar.
 * Para un enlace con forma de botón: `className={buttonVariants(...)}`. Manual:
 * componentes/formularios.md.
 *
 * Variantes: `principal` (grafito), `secundario` (borde), `suave` (relleno claro), `texto` (sin
 * fondo), `peligro` (rojo lleno: solo para confirmar algo que no se deshace) y `peligro-suave` (borde
 * rojo: la acción que abre esa confirmación). En una banda `.tono-oscuro` se invierten solas.
 * Los nombres de antes siguen valiendo mientras se rehacen las pantallas: `primary` = principal,
 * `secondary` = secundario, `quiet` = texto, `danger` = peligro-suave, `destructive` = peligro.
 */
export const buttonVariants = cva(
  [
    'relative inline-flex max-w-full cursor-pointer items-center justify-center gap-2 rounded-boton border text-center font-medium text-balance no-underline select-none',
    'min-h-(--alto-control) px-4 py-1.5 text-sm',
    'transition-transform duration-(--dur-instante) ease-estandar enabled:active:scale-[0.98] motion-reduce:transition-none',
    '[&>svg]:size-[18px] [&>svg]:shrink-0',
    'disabled:cursor-not-allowed disabled:border-transparent disabled:bg-deshabilitado-fondo disabled:text-deshabilitado-texto disabled:shadow-none',
    'aria-disabled:cursor-not-allowed aria-disabled:border-transparent aria-disabled:bg-deshabilitado-fondo aria-disabled:text-deshabilitado-texto aria-disabled:shadow-none',
    'aria-busy:cursor-progress',
  ],
  {
    variants: {
      variant: {
        principal:
          'border-transparent bg-accion text-sobre-accion shadow-boton hover:bg-accion-encima in-[.tono-oscuro]:shadow-none',
        secundario: 'border-borde-campo bg-superficie text-texto hover:bg-superficie-encima',
        suave: 'border-transparent bg-accion-suave text-texto hover:bg-accion-suave-encima',
        texto: 'border-transparent bg-transparent px-3 text-texto hover:bg-accion-suave',
        peligro: 'border-transparent bg-error text-sobre-accion hover:bg-error-encima',
        'peligro-suave': 'border-error bg-transparent text-error hover:bg-error-fondo',
        // Nombres de antes (se quitan al terminar el rediseño de las pantallas).
        primary:
          'border-transparent bg-accion text-sobre-accion shadow-boton hover:bg-accion-encima in-[.tono-oscuro]:shadow-none',
        secondary: 'border-borde-campo bg-superficie text-texto hover:bg-superficie-encima',
        quiet: 'border-transparent bg-transparent px-3 text-texto hover:bg-accion-suave',
        danger: 'border-error bg-transparent text-error hover:bg-error-fondo',
        destructive: 'border-transparent bg-error text-sobre-accion hover:bg-error-encima',
      },
      size: {
        s: 'min-h-(--alto-control-s) gap-1.5 rounded-control px-3 text-xs [&>svg]:size-4',
        m: '',
        l: 'min-h-(--alto-control-l) px-6 text-base [&>svg]:size-5',
      },
      /** Solo ícono: cuadrado, con `aria-label` obligatorio (ver `IconButton`). */
      icon: { true: 'aspect-square px-0', false: '' },
      width: { auto: '', full: 'w-full' },
    },
    defaultVariants: { variant: 'principal', size: 'm', icon: false, width: 'auto' },
  },
);

export type ButtonProps = ComponentProps<'button'> &
  VariantProps<typeof buttonVariants> & {
    /** Mientras se envía: el botón se desactiva, conserva su ancho y dice qué está pasando. */
    pending?: boolean;
    pendingLabel?: string;
  };

export function Button({
  className,
  variant,
  size,
  icon,
  width,
  pending = false,
  pendingLabel,
  disabled,
  children,
  type = 'button',
  ...props
}: ButtonProps) {
  return (
    <button
      type={type}
      className={cn(buttonVariants({ variant, size, icon, width }), className)}
      disabled={disabled === true || pending}
      aria-busy={pending || undefined}
      {...props}
    >
      {pending ? (
        <span
          aria-hidden="true"
          className="size-[18px] animate-girar rounded-full border-2 border-current border-r-transparent"
        />
      ) : null}
      {pending && pendingLabel ? pendingLabel : children}
    </button>
  );
}

/** Botón de solo ícono: el nombre para el lector es obligatorio. */
export function IconButton({
  label,
  ...props
}: Omit<ButtonProps, 'icon' | 'aria-label'> & { label: string }) {
  return <Button {...props} icon aria-label={label} />;
}
