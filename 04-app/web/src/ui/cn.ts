import { type ClassValue, clsx } from 'clsx';
import { extendTailwindMerge } from 'tailwind-merge';

// tailwind-merge conoce los tamaños de Tailwind por su nombre (xs…3xl), que se conservan. Los propios
// hay que decírselos: sin esto, `text-ui` (tamaño) y `text-secundario` (color) se pisaban y el
// tamaño se perdía; y los radios del kit (`rounded-control`, `rounded-pastilla`…) no se resolvían.
const merge = extendTailwindMerge({
  extend: {
    theme: {
      text: ['2xs', 'ui'],
      radius: [
        'xs',
        'control',
        'boton',
        'menu',
        'tarjeta',
        'dialogo',
        'pastilla',
        'campo',
        'panel',
        'flota',
      ],
    },
  },
});

/** Une clases de Tailwind y resuelve los choques (`px-2` + `px-4` → `px-4`), como en shadcn/ui. */
export function cn(...inputs: ClassValue[]): string {
  return merge(clsx(inputs));
}
