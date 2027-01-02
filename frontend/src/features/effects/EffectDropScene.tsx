import { motion } from 'motion/react';
import type { CSSProperties } from 'react';
import { Compass, Feather, Hexagon, ShieldAlert, Sparkles } from 'lucide-react';
import type { Json } from '../../api/client';
import { categoryLabel } from '../../components/ui';
import './effect-drop.css';
import { EFFECT_DROP_MS, SHOT_TIMES, cameraShot, chosenCardShot, flock, flyBys } from './effect-drop-choreography';

function CardBack() {
  return <div className="drop-card-back">
    <span className="drop-card-edition">D&D</span>
    <span className="drop-card-seal"><Hexagon/><Sparkles/></span>
    <strong>Эффекты<br/>сессии</strong>
    <span className="drop-card-wordmark">SessionLab</span>
  </div>;
}

function ScenicCard({ kind, duration, delay = 0 }: { kind: number; duration: number; delay?: number }) {
  const category = ['gift', 'complication', 'paradox'][kind % 3];
  const Icon = category === 'complication' ? ShieldAlert : category === 'paradox' ? Compass : Feather;
  // Keep opacity on each flat face: an opacity group on the rotating wrapper
  // flattens CSS 3D and makes the two sides bleed through each other.
  const fade = { initial: { opacity: 0 }, animate: { opacity: [0, 1, 1, 0] }, transition: { duration, delay, times: [0, .06, .88, 1], ease: 'linear' as const } };
  return <>
    <motion.div className="drop-card-scenic drop-card-surface" data-category={category} {...fade}>
      <span className="drop-card-edition">{categoryLabel[category]}</span>
      <span className="drop-card-seal"><Hexagon/><Icon/></span>
      <strong>Эффекты<br/>D&D</strong>
      <span className="drop-card-wordmark">SessionLab</span>
    </motion.div>
    <motion.div className="effect-drop-reverse drop-card-surface" {...fade}><CardBack/></motion.div>
  </>;
}

export function EffectDropScene({ effect, choiceCount }: { effect?: Json; choiceCount: number }) {
  const category = effect?.category || 'gift';
  const Icon = category === 'complication' ? ShieldAlert : category === 'paradox' ? Compass : Feather;
  const duration = EFFECT_DROP_MS / 1000;
  return <div className="effect-drop-stage" aria-hidden="true">
    <motion.div className="effect-drop-floor"
      initial={{ opacity: 0, scale: 1.2, rotate: -16 }}
      animate={{ opacity: [0, 0, .25, .85, 1, 1], scale: [1.2, 1.2, 1.32, 1.5, 1.7, 2.05], rotate: [-16, -16, -13, -9, -4, 0] }}
      transition={{ duration, times: [0, .38, .52, .65, .84, 1], ease: 'easeInOut' }}/>
    <motion.div className="effect-drop-light"
      animate={{ x: ['-12%', '15%', '-10%', '8%', '0%'], y: ['6%', '-7%', '4%', '-4%', '0%'], opacity: [.35, .8, .45, .9, .65] }}
      transition={{ duration, times: [0, .23, .46, .7, 1], ease: 'easeInOut' }}/>
    <motion.div className="effect-drop-shadow"
      style={{ rotateX: 70 }}
      initial={{ opacity: 0, scale: .15 }} animate={{ opacity: [0, 0, .08, .65, .45, .35], scale: [.15, .15, .5, 1.08, .96, 1] }}
      transition={{ duration, times: [0, .58, .7, .79, .84, 1], ease: 'easeOut' }}/>
    <motion.div className="effect-drop-camera"
      initial={{ x: cameraShot.x[0], y: cameraShot.y[0], z: cameraShot.z[0], rotateX: cameraShot.rotateX[0], rotateY: cameraShot.rotateY[0], rotateZ: cameraShot.rotateZ[0], scale: cameraShot.scale[0] }}
      animate={cameraShot}
      transition={{ duration, times: SHOT_TIMES, ease: 'easeInOut' }}>
      {flock.map((flight, i) => <motion.div key={i} className="effect-drop-ambient"
        style={{ left: `${flight.left}%`, '--drop-blur': `${flight.blur}px` } as CSSProperties}
        initial={{ y: flight.height, x: 0, z: flight.depth, scale: flight.size, rotateX: flight.tilt, rotateY: flight.turn, rotateZ: flight.tilt / 2 }}
        animate={{ y: [flight.height, flight.height + 90, flight.height - 55, flight.height + 130, 560],
          x: [0, flight.drift, -flight.drift / 2, flight.drift * 1.3, flight.drift],
          z: [flight.depth, flight.depth + 150, flight.depth + 330, flight.depth + 120, flight.depth - 80],
          rotateX: [flight.tilt, flight.tilt + 90, flight.tilt - 120, flight.tilt + 140, flight.tilt + 200],
          rotateY: [flight.turn, flight.turn + 180, flight.turn + 340, flight.turn + 560, flight.turn + 680],
          rotateZ: [flight.tilt / 2, flight.tilt - 95, flight.tilt + 150, flight.tilt + 250, flight.tilt + 310] }}
        transition={{ duration: duration * (.74 - flight.delay), delay: duration * flight.delay, times: [0, .28, .5, .75, 1], ease: 'linear' }}>
        <ScenicCard kind={i} duration={duration * (.74 - flight.delay)} delay={duration * flight.delay}/>
      </motion.div>)}
      {flyBys.map((flight, i) => <motion.div key={`near-${i}`} className="effect-drop-flyby"
        initial={{ x: flight.x[0], y: flight.y[0], z: 40, rotateX: -35, rotateY: flight.turn, rotateZ: flight.tilt }}
        animate={{ x: flight.x, y: flight.y, z: [40, 300, 480],
          rotateX: [-35, 28, 96], rotateY: [flight.turn, flight.turn + 150, flight.turn + 300],
          rotateZ: [flight.tilt, -flight.tilt, flight.tilt * 2] }}
        transition={{ duration: duration * .23, delay: duration * flight.delay, times: [0, .45, 1], ease: 'easeInOut' }}>
        <ScenicCard kind={flight.kind} duration={duration * .23} delay={duration * flight.delay}/>
      </motion.div>)}
      <motion.div className="effect-drop-winner" data-category={category}
        initial={{ x: chosenCardShot.x[0], y: chosenCardShot.y[0], z: chosenCardShot.z[0], rotateX: chosenCardShot.rotateX[0], rotateY: chosenCardShot.rotateY[0], rotateZ: chosenCardShot.rotateZ[0], scale: chosenCardShot.scale[0] }}
        animate={chosenCardShot}
        transition={{ duration, times: SHOT_TIMES, ease: 'easeInOut' }}>
        <div className="effect-drop-face">
          <div className="drop-face-top"><span>{effect ? categoryLabel[category] || 'Эффект' : 'Особый выбор'}</span><Hexagon size={15}/></div>
          <div className="drop-face-emblem"><Hexagon/><Icon/></div>
          <h3>{effect?.title || 'Три пути истории'}</h3>
          <p>{effect?.summary || effect?.description || `Выберите одну из ${choiceCount} сохранённых карточек.`}</p>
          <div className="drop-face-bottom"><span>{effect?.duration || 'На эту сессию'}</span><span>D&D</span></div>
          <motion.div className="drop-face-sheen" animate={{ x: ['-140%', '20%', '130%', '-50%', '60%', '160%'], opacity: [.04, .2, .06, .18, .1, .06] }} transition={{ duration, times: [0, .24, .43, .65, .84, 1], ease: 'easeInOut' }}/>
        </div>
        <div className="effect-drop-reverse"><CardBack/></div>
      </motion.div>
    </motion.div>
    <div className="effect-drop-vignette"/>
  </div>;
}
