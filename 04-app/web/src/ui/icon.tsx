import { type ComponentProps, createElement, type ReactNode } from 'react';
import { cn } from './cn.ts';
import type { IconNode } from './iconos/icon-node.ts';

export type { IconElement, IconNode } from './iconos/icon-node.ts';

/** Tamaños del kit (iconos.html): 16 en texto chico, 18 en botones, 20 por defecto, 22–24 en barras. */
export type IconSize = 16 | 18 | 20 | 22 | 24;

function draw(node: IconNode): ReactNode[] {
  return node.map(([tag, attrs, children], index) =>
    createElement(tag, { ...attrs, key: index }, children ? draw(children) : undefined),
  );
}

export type IconProps = Omit<ComponentProps<'svg'>, 'children'> & {
  /** El ícono, importado de su juego: `import { agregar } from '@crm/ui/iconos/general'`. */
  icon: IconNode;
  size?: IconSize;
  /**
   * Solo si el ícono va sin texto al lado y dice algo por sí mismo. Sin `label`, el ícono es
   * decorativo (`aria-hidden`) y el nombre lo lleva el texto o el botón (`IconButton label`).
   */
  label?: string;
};

/**
 * Ícono del sistema p4p (kit: iconos.html; PP-14). Trazo 2 en una cuadrícula de 24, puntas
 * redondas, color del texto (`currentColor`). Cada juego es un módulo y la pantalla importa solo
 * los que usa: `@crm/ui/iconos/general`, `@crm/ui/iconos/estado` y `@crm/ui/iconos/rubros`.
 * Manual: fundamentos/iconos-y-sello.md (con las equivalencias de Lucide).
 */
export function Icon({ icon, size = 20, label, className, ...props }: IconProps) {
  return (
    <svg
      xmlns="http://www.w3.org/2000/svg"
      viewBox="0 0 24 24"
      width={size}
      height={size}
      fill="none"
      stroke="currentColor"
      strokeWidth={2}
      strokeLinecap="round"
      strokeLinejoin="round"
      focusable="false"
      className={cn('shrink-0', className)}
      {...(label ? { role: 'img', 'aria-label': label } : { 'aria-hidden': true })}
      {...props}
    >
      {draw(icon)}
    </svg>
  );
}
