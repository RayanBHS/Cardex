import React, { useState } from 'react';

// ============================================================================
// TYPES
// ============================================================================
export interface SpecItem {
  label: string;
  value: string | number;
}

export interface CardexData {
  title: string;
  subtitle?: string;
  imageUrl: string;
  badge?: string;
  countryFlag?: string;
  specs: SpecItem[];
}

export interface TabItem {
  id: string;
  label: string;
  icon: React.ReactNode;
}

// ============================================================================
// 1. LIQUID GLASS CARDEX CARD (React + Tailwind CSS)
// ============================================================================
export const CardexGlassCard: React.FC<{ data: CardexData; onClick?: () => void }> = ({
  data,
  onClick,
}) => {
  return (
    <div
      onClick={onClick}
      className="relative w-full max-w-md p-4 rounded-[32px] bg-white/10 dark:bg-white/[0.08] backdrop-blur-xl border border-white/40 dark:border-white/15 shadow-2xl transition-all duration-300 hover:scale-[1.02] cursor-pointer text-slate-900 dark:text-white"
    >
      {/* Media Box */}
      <div className="relative w-full h-56 rounded-[20px] overflow-hidden mb-4">
        <img
          src={data.imageUrl}
          alt={data.title}
          className="w-full h-full object-cover"
        />

        {/* Floating Badge */}
        {data.badge && (
          <div className="absolute top-3 left-3 px-3 py-1 rounded-full bg-black/60 backdrop-blur-md border border-white/20 text-white text-xs font-bold flex items-center gap-1.5 shadow-lg">
            {data.countryFlag && <span>{data.countryFlag}</span>}
            <span>{data.badge}</span>
          </div>
        )}
      </div>

      {/* Title */}
      <div className="text-center mb-4">
        <h3 className="text-xl font-black tracking-wide uppercase">{data.title}</h3>
        {data.subtitle && (
          <p className="text-xs text-slate-500 dark:text-slate-400 font-medium">{data.subtitle}</p>
        )}
      </div>

      {/* Specs Grid */}
      <div className="grid grid-cols-3 gap-2.5">
        {data.specs.slice(0, 6).map((spec, idx) => (
          <div
            key={idx}
            className="bg-white/80 dark:bg-[#1C1C1E] p-2.5 rounded-2xl text-center flex flex-col items-center justify-center shadow-sm"
          >
            <span className="text-lg font-black leading-none text-slate-900 dark:text-white">
              {spec.value}
            </span>
            <span className="text-[10px] font-extrabold uppercase tracking-wider text-slate-500 dark:text-slate-400 mt-1">
              {spec.label}
            </span>
          </div>
        ))}
      </div>
    </div>
  );
};

// ============================================================================
// 2. CYBER NEON CARDEX CARD (React + Tailwind CSS)
// ============================================================================
export const CardexCyberCard: React.FC<{ data: CardexData; onClick?: () => void }> = ({
  data,
  onClick,
}) => {
  return (
    <div
      onClick={onClick}
      className="relative w-full max-w-md p-[2px] rounded-[32px] bg-gradient-to-r from-pink-500 via-indigo-500 to-cyan-400 shadow-[0_0_25px_rgba(94,92,230,0.35)] transition-all duration-300 hover:scale-[1.02] cursor-pointer"
    >
      <div className="w-full h-full p-4 rounded-[30px] bg-[#0d0e12] text-white">
        {/* Media Box */}
        <div className="relative w-full h-56 rounded-[20px] overflow-hidden mb-4 border border-indigo-500/30">
          <img
            src={data.imageUrl}
            alt={data.title}
            className="w-full h-full object-cover"
          />
          {data.badge && (
            <div className="absolute top-3 left-3 px-3 py-1 rounded-full bg-indigo-950/80 border border-indigo-400/40 text-cyan-300 text-xs font-bold tracking-wider uppercase">
              {data.badge}
            </div>
          )}
        </div>

        {/* Title */}
        <div className="text-center mb-4">
          <h3 className="text-xl font-black tracking-widest text-transparent bg-clip-text bg-gradient-to-r from-white via-indigo-200 to-cyan-300 uppercase">
            {data.title}
          </h3>
          {data.subtitle && (
            <p className="text-xs text-indigo-300/70 font-medium tracking-wide">{data.subtitle}</p>
          )}
        </div>

        {/* Specs Grid */}
        <div className="grid grid-cols-3 gap-2.5">
          {data.specs.slice(0, 6).map((spec, idx) => (
            <div
              key={idx}
              className="bg-indigo-950/40 border border-indigo-500/20 p-2.5 rounded-2xl text-center flex flex-col items-center justify-center"
            >
              <span className="text-lg font-black leading-none text-cyan-300">
                {spec.value}
              </span>
              <span className="text-[9px] font-bold uppercase tracking-wider text-indigo-200/60 mt-1">
                {spec.label}
              </span>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
};

// ============================================================================
// 3. LIQUID GLASS FLOATING TASKBAR / NAVIGATION DOCK (React + Tailwind CSS)
// ============================================================================
export interface LiquidTaskbarProps {
  tabs: TabItem[];
  activeTabId: string;
  onTabChange: (id: string) => void;
  onCentralAction?: () => void;
  centralIcon?: React.ReactNode;
}

export const LiquidFloatingTaskbar: React.FC<LiquidTaskbarProps> = ({
  tabs,
  activeTabId,
  onTabChange,
  onCentralAction,
  centralIcon,
}) => {
  const leftTabs = tabs.slice(0, 2);
  const rightTabs = tabs.slice(2, 4);

  return (
    <div className="fixed bottom-5 left-1/2 -translate-x-1/2 w-[calc(100%-32px)] max-w-md z-50">
      <div className="relative h-[72px] px-3 rounded-full bg-neutral-900/75 dark:bg-black/70 backdrop-blur-2xl border border-white/20 dark:border-white/10 shadow-[0_16px_40px_rgba(0,0,0,0.5)] flex items-center justify-between">
        {/* Left Tabs */}
        <div className="flex-1 flex items-center justify-around h-full">
          {leftTabs.map((tab) => {
            const isActive = tab.id === activeTabId;
            return (
              <button
                key={tab.id}
                onClick={() => onTabChange(tab.id)}
                className={`flex flex-col items-center justify-center transition-colors duration-200 ${
                  isActive ? 'text-indigo-400 font-bold' : 'text-white/40 hover:text-white/70'
                }`}
              >
                <div className="text-xl mb-0.5">{tab.icon}</div>
                <span className="text-[10px] tracking-tight">{tab.label}</span>
              </button>
            );
          })}
        </div>

        {/* Space Reservation for Central Button */}
        <div className="w-16" />

        {/* Right Tabs */}
        <div className="flex-1 flex items-center justify-around h-full">
          {rightTabs.map((tab) => {
            const isActive = tab.id === activeTabId;
            return (
              <button
                key={tab.id}
                onClick={() => onTabChange(tab.id)}
                className={`flex flex-col items-center justify-center transition-colors duration-200 ${
                  isActive ? 'text-indigo-400 font-bold' : 'text-white/40 hover:text-white/70'
                }`}
              >
                <div className="text-xl mb-0.5">{tab.icon}</div>
                <span className="text-[10px] tracking-tight">{tab.label}</span>
              </button>
            );
          })}
        </div>

        {/* Floating Central Action Button */}
        <button
          onClick={onCentralAction}
          className="absolute -top-1.5 left-1/2 -translate-x-1/2 w-19 h-19 rounded-full bg-gradient-to-br from-neutral-800 to-black border-2 border-indigo-500 shadow-[0_8px_24px_rgba(94,92,230,0.45)] flex items-center justify-center text-white text-2xl hover:scale-105 active:scale-95 transition-all duration-200 z-10"
        >
          {centralIcon || (
            <svg className="w-8 h-8 fill-current" viewBox="0 0 24 24">
              <path d="M12 15.25a3.25 3.25 0 1 0 0-6.5 3.25 3.25 0 0 0 0 6.5Z" />
              <path fillRule="evenodd" d="M9 3a1 1 0 0 0-.8.4L6.6 5.6H4a2 2 0 0 0-2 2v11a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-11a2 2 0 0 0-2-2h-2.6l-1.6-2.2A1 1 0 0 0 15 3H9Zm3 14a5 5 0 1 0 0-10 5 5 0 0 0 0 10Z" clipRule="evenodd" />
            </svg>
          )}
        </button>
      </div>
    </div>
  );
};
