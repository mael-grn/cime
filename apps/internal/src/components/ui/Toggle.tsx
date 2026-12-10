'use client';

import { motion } from "framer-motion";



export default function Toggle(props: {enabled: boolean, onClickAction: () => void, loading?: boolean}) {
    return <motion.button
        type="button"
        role="switch"
        aria-checked={props.enabled}
        aria-label="Activer ou désactiver les animations"
        onClick={props.onClickAction}
        initial={{ borderRadius: 20 }}
        animate={{ borderRadius: props.enabled ? 20 : 10 }}
        whileHover={{ scale: 1.05 }}
        whileTap={{ scale: 0.95 }}
        transition={{ type: 'spring', stiffness: 500, damping: 30 }}
        className={`relative w-14 h-8 p-1 cursor-pointer outline-none ${
            props.enabled ? 'bg-primaire' : 'bg-surface ring-2 ring-inset ring-trait'
        }`}
    >
        <motion.div
            layout
            transition={{ type: 'spring', stiffness: 500, damping: 30 }}
            initial={{ borderRadius: 16 }}
            animate={{
                x: props.enabled ? 24 : 0,
                borderRadius: props.enabled ? 16 : 8,
            }}
            className={`size-6 ${
                props.enabled ? 'bg-sur-primaire' : 'bg-encre-2'
            }`}
        />
    </motion.button>
}