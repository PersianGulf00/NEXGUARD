import { BRAND_NAME, BRAND_TAGLINE } from '@/constants/Project'
import { FC } from 'react'

const FooterContent = () => {
  return (
    <p className="text-muted-foreground inline-flex flex-grow items-center justify-center gap-2 text-center text-[11px]">
      <span className="size-1.5 rounded-full bg-brand-gradient" aria-hidden />
      <span className="ng-wordmark text-[0.6rem]">{BRAND_NAME}</span>
      <span className="opacity-40">/</span>
      <span className="tracking-[0.18em] uppercase opacity-70">{BRAND_TAGLINE}</span>
    </p>
  )
}

export const Footer: FC = ({ ...props }) => {
  return (
    <div className="relative flex w-full pt-1 pb-3" {...props}>
      <FooterContent />
    </div>
  )
}
