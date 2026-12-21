# 🚀 Pack Vibe Prompts — Cardex & Liquid Glass Navigation System

Ce guide regroupe les **prompts optimisés à copier-coller dans vos outils de Vibe Coding** (Bolt.new, Lovable.dev, v0.dev, Cursor, Antigravity, Replit, Claude, ChatGPT, etc.) pour générer directement des interfaces Cardex d'exception.

---

## 📱 Prompt 1 : Carte Collector "Liquid Glass Cardex" (React / Tailwind)

> **Copiez-collez ce prompt dans Bolt, Lovable ou v0 :**
>
> "Crée un composant de carte de collection style 'Cardex Apple Liquid Glass' en React et Tailwind CSS.
>
> **Directives de Design System :**
> 1. **Style Verre Dépoli (Glassmorphism)** : Fond translucide `bg-white/10 dark:bg-white/[0.08]`, flou d'arrière-plan `backdrop-blur-xl`, bordures fines semi-transparente `border-white/20`, et rayon très arrondi `rounded-[32px]`.
> 2. **Zone Média Photo** : Conteneur supérieur de photo 16:9 (`rounded-[20px]`) avec un badge pilule flottant en haut à gauche (`bg-black/60 backdrop-blur-md` avec drapeau pays et tag de rareté).
> 3. **Titre & Sous-titre** : Nom en majuscules grasses (`font-black tracking-wide`) et marque/sous-titre discret en dessous.
> 4. **Grille de Caractéristiques (3x2)** : 6 petits pavés rectangulaires arrondis (`rounded-2xl bg-white/80 dark:bg-[#1C1C1E]`) affichant les chiffres clés en très gros (Vitesse, Puissance, 0-100km/h, Valeur, Autonomie, Rareté).
> 5. **Animations** : Effet de survol 3D tilt léger (`hover:scale-[1.02] transition-transform duration-300`)."

---

## ⛵ Prompt 2 : Taskbar Flottante Liquid Glass (Floating Dock + Central Action Button)

> **Copiez-collez ce prompt dans n'importe quel générateur IA web/mobile :**
>
> "Génère une barre de navigation flottante (Taskbar Dock) style iOS Liquid Glass pour le bas de l'écran.
>
> **Directives Techniques & Layout :**
> 1. **Positionnement** : Flottant en bas à `20px` du bas de page, centré avec `max-w-md w-[calc(100%-32px)]`.
> 2. **Pilule de Verre** : Hauteur de `72px`, coins `rounded-full`, fond sombre translucide `bg-neutral-900/75 backdrop-blur-2xl`, bordure subtile et ombre portée aérienne `shadow-2xl`.
> 3. **Dispositions des Onglets** : 2 onglets à gauche ('Accueil', 'Collection') et 2 onglets à droite ('Succès', 'Menu') avec icônes + labels discrets.
> 4. **Bouton d'Action Central Surélevé** : Un gros bouton circulaire de `76px` centré en position absolue (`-top-1.5`), qui dépasse légèrement du dock vers le haut. Fond en dégradé noir/gris, bordure d'accent indigo (`#5E5CE6`), ombre lumineuse (`shadow-[0_8px_24px_rgba(94,92,230,0.45)]`), contenant une icône d'appareil photo/scanner.
> 5. **Effet Interactif** : Animation d'agrandissement au survol et clic tactile réactif."

---

## ⚡ Prompt 3 : Carte Futuriste Cyber Néon

> **Copiez-collez ce prompt pour un thème Cyberpunk / High-Tech :**
>
> "Crée une carte Cardex haut de gamme style Cyber Neon avec bordure animée en dégradé tournant.
>
> **Règles visuelles :**
> - Contour en dégradé néon réactif (`conic-gradient(#FF2D55, #5E5CE6, #007AFF, #00F5D4)`) avec animation de rotation 360°.
> - Fond intérieur sombre pur (`#0d0e12`), typographies lumineuses avec dégradé de couleur en masque de texte (`bg-clip-text text-transparent`).
> - Grille de statistiques futuristes néon bleu/cyan."

---

## 🎨 Token & Palette Hexadécimale à Fournir à l'IA

Quand vous discutez avec une IA de Vibe Coding, vous pouvez lui donner ce bloc de tokens :
```json
{
  "primaryIndigo": "#5E5CE6",
  "primaryBlue": "#007AFF",
  "darkSurface": "#1C1C1E",
  "glassBlur": "20px",
  "outerCardRadius": "32px",
  "innerMediaRadius": "20px",
  "taskbarHeight": "72px",
  "centralButtonSize": "76px"
}
```
