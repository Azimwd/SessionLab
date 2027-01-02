import { motion } from 'motion/react';
import { Compass, Feather, Hexagon, ShieldAlert, Sparkles } from 'lucide-react';
import type { Json } from '../../api/client';
import { categoryLabel } from '../../components/ui';
import './effect-drop.css';

export const EFFECT_DROP_MS = 4200;

const flights = [
  { left: 8, drift: 35, depth: -190, tilt: 36, turn: -110, delay: 0, size: .61 },
  { left: 27, drift: -26, depth: -270, tilt: -25, turn: 145, delay: .16, size: .51 },
  { left: 73, drift: 29, depth: -230, tilt: 52, turn: -150, delay: .04, size: .57 },
  { left: 91, drift: -40, depth: -140, tilt: -32, turn: 100, delay: .29, size: .7 },
  { left: 42, drift: -65, depth: -350, tilt: 16, turn: 165, delay: .34, size: .46 },
  { left: 58, drift: 70, depth: -310, tilt: -48, turn: -130, delay: .12, size: .48 },
  { left: 3, drift: -22, depth: 85, tilt: 64, turn: 125, delay: .48, size: .83 },
  { left: 97, drift: 26, depth: 110, tilt: -58, turn: -105, delay: .62, size: .85 },
];

function CardBack() {
  return <div className="drop-card-back">
    <span className="drop-card-edition">D&D</span>
    <span className="drop-card-seal"><Hexagon/><Sparkles/></span>
    <strong>Эффекты<br/>сессии</strong>
    <span className="drop-card-wordmark">SessionLab</span>
  </div>;
}

export function EffectDropScene({ effect, choiceCount }: { effect?: Json; choiceCount: number }) {
  const category = effect?.category || 'gift';
  const Icon = category === 'complication' ? ShieldAlert : category === 'paradox' ? Compass : Feather;
  return <div className="effect-drop-stage" aria-hidden="true">
    <div className="effect-drop-floor"/>
    <div className="effect-drop-light"/>
    <motion.div className="effect-drop-shadow"
      style={{ rotateX: 70 }}
      initial={{ opacity: 0, scale: .2 }} animate={{ opacity: [0, .12, .65, .55], scale: [.2, .4, 1.04, .95] }}
      transition={{ duration: 3.45, times: [0, .45, .8, 1], ease: 'easeOut' }}/>
    <motion.div className="effect-drop-camera"
      initial={{ rotateX: 0, scale: 1 }}
      animate={{ rotateX: [0, 0, -50], scale: [1, 1, 1.12] }}
      transition={{ duration: EFFECT_DROP_MS / 1000, times: [0, .72, 1], ease: 'easeInOut' }}>
      {flights.map((flight, i) => <motion.div key={i} className="effect-drop-ambient"
        style={{ left: `${flight.left}%`, z: flight.depth, scale: flight.size }}
        initial={{ y: -190, x: 0, rotateX: 70, rotateY: flight.turn, rotateZ: flight.tilt, opacity: .3 }}
        animate={{ y: [-190, -20, 440], x: [0, flight.drift / 2, flight.drift],
          rotateX: [70, -45, 90], rotateY: [flight.turn, flight.turn + 95, flight.turn + 190],
          rotateZ: [flight.tilt, -flight.tilt / 2, -flight.tilt], opacity: [.3, .7, 0] }}
        transition={{ duration: 3.15, delay: flight.delay, times: [0, .48, 1], ease: 'easeIn' }}>
        <CardBack/>
      </motion.div>)}
      <motion.div className="effect-drop-winner" data-category={category}
        initial={{ x: '28%', y: '-155%', z: 240, rotateX: 38, rotateY: -210, rotateZ: -28, scale: .65, opacity: 0 }}
        animate={{ x: ['28%', '14%', '-3%', '0%', '0%', '0%'],
          y: ['-155%', '-73%', '18%', '9%', '13%', '13%'], z: [240, 150, 0, 18, 0, 0],
          rotateX: [38, 20, 73, 62, 70, 70], rotateY: [-210, -150, -12, 5, 0, 0],
          rotateZ: [-28, -15, 8, -2, 1, 1], scale: [.65, .82, 1, 1, 1, 1], opacity: [0, 1, 1, 1, 1, 1] }}
        transition={{ duration: EFFECT_DROP_MS / 1000, times: [0, .35, .66, .74, .82, 1], ease: ['easeIn', 'easeIn', 'easeOut', 'easeOut', 'easeInOut'] }}>
        <div className="effect-drop-face">
          <div className="drop-face-top"><span>{effect ? categoryLabel[category] || 'Эффект' : 'Особый выбор'}</span><Hexagon size={15}/></div>
          <div className="drop-face-emblem"><Hexagon/><Icon/></div>
          <h3>{effect?.title || 'Три пути истории'}</h3>
          <p>{effect?.summary || effect?.description || `Выберите одну из ${choiceCount} сохранённых карточек.`}</p>
          <div className="drop-face-bottom"><span>{effect?.duration || 'На эту сессию'}</span><span>D&D</span></div>
        </div>
        <div className="effect-drop-reverse"><CardBack/></div>
      </motion.div>
    </motion.div>
  </div>;
}
