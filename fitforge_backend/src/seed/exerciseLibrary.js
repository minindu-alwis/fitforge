'use strict';
/**
 * Built-in exercise library. These records have ownerId = null, are visible to every user and
 * cannot be edited or deleted. Ids are fixed so that plans created on different phones refer to
 * the same exercise. The phone downloads the library on its first sync after login and keeps
 * a copy in SQLite, so it is available offline from then on.
 */
const E = (id, name, muscle, equipment, instructions) => ({ id: `ex-${id}`, name, muscle, equipment, instructions });

module.exports = [
  // chest
  E('bench-press', 'Barbell Bench Press', 'chest', 'barbell', 'Lie on the bench, lower the bar to mid-chest with elbows at about 45 degrees, then press up.'),
  E('incline-db-press', 'Incline Dumbbell Press', 'chest', 'dumbbell', 'Set the bench to 30 degrees. Press the dumbbells up and slightly together.'),
  E('push-up', 'Push-up', 'chest', 'bodyweight', 'Hands under shoulders, body in a straight line. Lower until the chest is close to the floor.'),
  E('cable-fly', 'Cable Fly', 'chest', 'cable', 'With a slight bend in the elbows, bring the handles together in a wide hugging arc.'),
  E('chest-press-machine', 'Machine Chest Press', 'chest', 'machine', 'Adjust the seat so the handles are at chest height. Press forward without locking the elbows.'),
  E('db-floor-press', 'Dumbbell Floor Press', 'chest', 'dumbbell', 'Lie on the floor and press the dumbbells up; the floor limits the range to protect the shoulders.'),
  // back
  E('deadlift', 'Deadlift', 'back', 'barbell', 'Bar over mid-foot, flat back, push the floor away and stand tall. Lower with control.'),
  E('pull-up', 'Pull-up', 'back', 'bodyweight', 'Hang with straight arms and pull until the chin passes the bar.'),
  E('bent-over-row', 'Barbell Bent-over Row', 'back', 'barbell', 'Hinge to about 45 degrees and pull the bar to the lower ribs.'),
  E('one-arm-db-row', 'One-arm Dumbbell Row', 'back', 'dumbbell', 'Support yourself on a bench and pull the dumbbell to the hip.'),
  E('lat-pulldown', 'Lat Pulldown', 'back', 'cable', 'Pull the bar to the upper chest while keeping the torso still.'),
  E('seated-cable-row', 'Seated Cable Row', 'back', 'cable', 'Sit tall and pull the handle to the stomach, squeezing the shoulder blades.'),
  E('band-row', 'Resistance Band Row', 'back', 'band', 'Anchor the band in front of you and row the handles to the ribs.'),
  E('inverted-row', 'Inverted Row', 'back', 'bodyweight', 'Hang under a low bar or table edge and pull the chest up to it.'),
  // shoulders
  E('ohp', 'Overhead Press', 'shoulders', 'barbell', 'Press the bar from the front of the shoulders to overhead, squeezing the glutes.'),
  E('db-shoulder-press', 'Seated Dumbbell Shoulder Press', 'shoulders', 'dumbbell', 'Press the dumbbells overhead from shoulder height.'),
  E('lateral-raise', 'Lateral Raise', 'shoulders', 'dumbbell', 'Raise the dumbbells out to the sides until the arms are parallel to the floor.'),
  E('face-pull', 'Face Pull', 'shoulders', 'cable', 'Pull the rope towards the face with the elbows high.'),
  E('pike-push-up', 'Pike Push-up', 'shoulders', 'bodyweight', 'Hips high in an upside-down V; lower the head towards the floor.'),
  E('kb-press', 'Kettlebell Press', 'shoulders', 'kettlebell', 'Press one kettlebell overhead from the rack position.'),
  // arms
  E('barbell-curl', 'Barbell Curl', 'biceps', 'barbell', 'Elbows by your sides; curl the bar up without swinging.'),
  E('db-curl', 'Dumbbell Curl', 'biceps', 'dumbbell', 'Curl the dumbbells, turning the palms up as they rise.'),
  E('hammer-curl', 'Hammer Curl', 'biceps', 'dumbbell', 'Curl with palms facing each other.'),
  E('band-curl', 'Band Curl', 'biceps', 'band', 'Stand on the band and curl the handles up.'),
  E('triceps-pushdown', 'Triceps Pushdown', 'triceps', 'cable', 'Elbows fixed by the sides; push the bar down until the arms are straight.'),
  E('overhead-db-extension', 'Overhead Dumbbell Extension', 'triceps', 'dumbbell', 'Hold one dumbbell overhead and lower it behind the head.'),
  E('bench-dip', 'Bench Dip', 'triceps', 'bodyweight', 'Hands on a bench behind you; bend the elbows to lower, then press up.'),
  E('close-grip-bench', 'Close-grip Bench Press', 'triceps', 'barbell', 'Bench press with hands shoulder-width apart, elbows tucked.'),
  E('farmer-carry', "Farmer's Carry", 'forearms', 'dumbbell', 'Hold heavy dumbbells by your sides and walk tall.'),
  // core
  E('plank', 'Plank', 'abs', 'bodyweight', 'Forearms under shoulders, body straight. Hold the position (log seconds as reps).'),
  E('hanging-knee-raise', 'Hanging Knee Raise', 'abs', 'bodyweight', 'Hang from a bar and lift the knees to the chest.'),
  E('cable-crunch', 'Cable Crunch', 'abs', 'cable', 'Kneel facing the cable and crunch the elbows towards the knees.'),
  E('dead-bug', 'Dead Bug', 'abs', 'bodyweight', 'On your back, lower the opposite arm and leg while keeping the lower back flat.'),
  E('russian-twist', 'Russian Twist', 'abs', 'kettlebell', 'Sit leaning back and rotate the weight from side to side.'),
  // legs
  E('back-squat', 'Barbell Back Squat', 'quads', 'barbell', 'Bar on the upper back, sit down between the hips until thighs are parallel, then stand.'),
  E('goblet-squat', 'Goblet Squat', 'quads', 'dumbbell', 'Hold a dumbbell at the chest and squat with the elbows inside the knees.'),
  E('leg-press', 'Leg Press', 'quads', 'machine', 'Feet shoulder-width on the platform; lower until the knees reach about 90 degrees.'),
  E('bodyweight-squat', 'Bodyweight Squat', 'quads', 'bodyweight', 'Squat down with the chest up and the weight in the heels.'),
  E('walking-lunge', 'Walking Lunge', 'quads', 'dumbbell', 'Step forward into a lunge and alternate legs as you walk.'),
  E('leg-extension', 'Leg Extension', 'quads', 'machine', 'Straighten the knees against the pad, then lower slowly.'),
  E('rdl', 'Romanian Deadlift', 'hamstrings', 'barbell', 'Soft knees, push the hips back and lower the bar along the legs until you feel a stretch.'),
  E('db-rdl', 'Dumbbell Romanian Deadlift', 'hamstrings', 'dumbbell', 'Hinge at the hips with dumbbells in front of the thighs.'),
  E('leg-curl', 'Lying Leg Curl', 'hamstrings', 'machine', 'Curl the pad towards the glutes, then lower slowly.'),
  E('hip-thrust', 'Barbell Hip Thrust', 'glutes', 'barbell', 'Upper back on a bench, drive the hips up until the body is flat.'),
  E('glute-bridge', 'Glute Bridge', 'glutes', 'bodyweight', 'Lie on your back and lift the hips by squeezing the glutes.'),
  E('kb-swing', 'Kettlebell Swing', 'glutes', 'kettlebell', 'Hinge and snap the hips forward to swing the bell to chest height.'),
  E('band-walk', 'Banded Lateral Walk', 'glutes', 'band', 'Band above the knees; take small steps sideways in a half squat.'),
  E('calf-raise', 'Standing Calf Raise', 'calves', 'bodyweight', 'Rise onto the toes, pause, and lower slowly.'),
  E('seated-calf-raise', 'Seated Calf Raise', 'calves', 'machine', 'Raise the heels against the pad with knees bent.'),
  // cardio / conditioning
  E('treadmill-run', 'Treadmill Run', 'cardio', 'machine', 'Steady run. Log minutes as reps and incline or speed in the notes.'),
  E('rowing-machine', 'Rowing Machine', 'cardio', 'machine', 'Legs, then body, then arms. Log minutes as reps.'),
  E('burpee', 'Burpee', 'cardio', 'bodyweight', 'Squat, kick back to a plank, return and jump.'),
  E('jump-rope', 'Jump Rope', 'cardio', 'other', 'Light, quick hops on the balls of the feet. Log minutes as reps.'),
];
