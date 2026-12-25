// GENERATED from docs/domain/styles.md (YAML appendix) by a one-off script.
// Edit the appendix first, then regenerate; do not hand-edit ids.
// ignore_for_file: prefer_const_constructors
import 'style_catalogue.dart';

const _sareeBlouseConstruction = [
  RawOption(
    'darted',
    'Darted (4-tuck)',
    StyleImpact.parameter,
    aliases: ['four tucks', 'classic'],
    adds: ['shoulder_to_apex'],
  ),
  RawOption(
    'half_katori',
    'Half katori',
    StyleImpact.geometry,
    aliases: ['yoke blouse', 'patti'],
    adds: ['yoke_depth'],
  ),
  RawOption(
    'full_katori',
    'Full katori',
    StyleImpact.geometry,
    aliases: ['katori', 'cup blouse'],
    adds: ['underbust', 'apex_distance'],
  ),
  RawOption(
    'princess',
    'Princess cut',
    StyleImpact.geometry,
    aliases: ['princess line'],
    adds: ['apex_distance', 'underbust', 'shoulder_to_apex'],
  ),
  RawOption(
    'corset',
    'Corset blouse',
    StyleImpact.geometry,
    aliases: ['boned'],
    adds: ['underbust'],
  ),
  RawOption(
    'angrakha_wrap',
    'Angrakha blouse',
    StyleImpact.geometry,
    aliases: ['wrap'],
  ),
];
const _sareeBlousePadding = [
  RawOption('none', 'No padding', StyleImpact.parameter),
  RawOption(
    'padded_cups',
    'Padded (cups)',
    StyleImpact.parameter,
    aliases: ['cup', 'padded'],
    adds: ['underbust', 'apex_distance'],
  ),
];
const _sareeBlouseFrontNeck = [
  RawOption('round', 'Round', StyleImpact.parameter, aliases: ['gol']),
  RawOption(
    'u_oval',
    'U / deep round',
    StyleImpact.parameter,
    aliases: ['oval'],
  ),
  RawOption('v', 'V', StyleImpact.parameter),
  RawOption('deep_v', 'Deep V', StyleImpact.parameter, aliases: ['plunge']),
  RawOption('square', 'Square', StyleImpact.parameter),
  RawOption('sweetheart', 'Sweetheart', StyleImpact.parameter),
  RawOption(
    'boat',
    'Boat',
    StyleImpact.parameter,
    aliases: ['bateau'],
    adds: ['neck_width'],
  ),
  RawOption(
    'high_neck',
    'High neck',
    StyleImpact.parameter,
    adds: ['neck_round'],
  ),
  RawOption(
    'chinese_collar',
    'Chinese collar',
    StyleImpact.geometry,
    aliases: ['mandarin'],
    adds: ['neck_round'],
  ),
  RawOption(
    'shirt_collar',
    'Shirt collar',
    StyleImpact.geometry,
    adds: ['neck_round'],
  ),
  RawOption(
    'peter_pan_collar',
    'Peter Pan collar',
    StyleImpact.geometry,
    adds: ['neck_round'],
  ),
  RawOption('halter', 'Halter', StyleImpact.geometry, adds: ['neck_round']),
  RawOption('keyhole', 'Keyhole', StyleImpact.geometry),
  RawOption('off_shoulder', 'Off-shoulder', StyleImpact.geometry),
  RawOption('queen_anne', 'Queen Anne', StyleImpact.geometry),
];
const _sareeBlouseBackNeck = [
  RawOption(
    'round',
    'Round',
    StyleImpact.parameter,
    aliases: ['pot'],
    adds: ['back_neck_depth'],
  ),
  RawOption(
    'deep_u',
    'Deep U',
    StyleImpact.parameter,
    aliases: ['deep round'],
    adds: ['back_neck_depth'],
  ),
  RawOption('v', 'V', StyleImpact.parameter, adds: ['back_neck_depth']),
  RawOption(
    'deep_v',
    'Deep V',
    StyleImpact.parameter,
    adds: ['back_neck_depth'],
  ),
  RawOption(
    'deep_square',
    'Deep square',
    StyleImpact.parameter,
    adds: ['back_neck_depth'],
  ),
  RawOption('boat_back', 'Boat', StyleImpact.parameter, adds: ['neck_width']),
  RawOption(
    'round_dori',
    'Round with dori',
    StyleImpact.parameter,
    aliases: ['tie back', 'string'],
    adds: ['back_neck_depth'],
  ),
  RawOption(
    'keyhole_back',
    'Keyhole',
    StyleImpact.geometry,
    aliases: ['eye cut'],
    adds: ['cutout_size'],
  ),
  RawOption(
    'jharokha',
    'Jharokha',
    StyleImpact.geometry,
    aliases: ['window cut'],
    adds: ['cutout_size'],
  ),
  RawOption(
    'backless_tieup',
    'Backless / tie-up',
    StyleImpact.geometry,
    aliases: ['open back'],
    adds: ['back_depth', 'open_width'],
  ),
  RawOption(
    'criss_cross',
    'Criss-cross',
    StyleImpact.geometry,
    aliases: ['cross back'],
    adds: ['strap_width'],
  ),
  RawOption(
    'racer_back',
    'Racer back',
    StyleImpact.geometry,
    adds: ['back_depth'],
  ),
  RawOption(
    'halter_back',
    'Halter back',
    StyleImpact.geometry,
    adds: ['neck_round'],
  ),
  RawOption(
    'high_collar_back',
    'High collar back',
    StyleImpact.geometry,
    adds: ['neck_round'],
  ),
  RawOption(
    'sheer_net_back',
    'Sheer / net back',
    StyleImpact.finish,
    aliases: ['illusion'],
  ),
];
const _sareeBlouseSleeveLength = [
  RawOption('sleeveless', 'Sleeveless', StyleImpact.parameter),
  RawOption(
    'strappy',
    'Strappy',
    StyleImpact.geometry,
    aliases: ['spaghetti'],
    adds: ['strap_width'],
  ),
  RawOption('cap', 'Cap', StyleImpact.parameter, adds: ['sleeve_round']),
  RawOption('short', 'Short', StyleImpact.parameter, adds: ['sleeve_round']),
  RawOption(
    'elbow',
    'Elbow',
    StyleImpact.parameter,
    aliases: ['half'],
    adds: ['sleeve_round', 'elbow_round'],
  ),
  RawOption(
    'three_quarter',
    '3/4',
    StyleImpact.parameter,
    adds: ['elbow_round', 'sleeve_end_round'],
  ),
  RawOption(
    'full',
    'Full',
    StyleImpact.parameter,
    adds: ['elbow_round', 'sleeve_end_round'],
  ),
];
const _sareeBlouseSleeveShape = [
  RawOption('straight', 'Straight', StyleImpact.parameter, aliases: ['fitted']),
  RawOption(
    'bell',
    'Bell',
    StyleImpact.parameter,
    aliases: ['flared'],
    adds: ['sleeve_end_flare'],
  ),
  RawOption('puff', 'Puff', StyleImpact.geometry, adds: ['puff_amount']),
  RawOption('balloon', 'Balloon', StyleImpact.geometry, adds: ['puff_amount']),
  RawOption('bishop', 'Bishop', StyleImpact.geometry, adds: ['cuff_round']),
  RawOption('flutter', 'Flutter', StyleImpact.geometry),
  RawOption('cold_shoulder', 'Cold shoulder', StyleImpact.geometry),
  RawOption('layered', 'Layered', StyleImpact.geometry, aliases: ['tiered']),
  RawOption('cutout_slit', 'Cut-out / slit', StyleImpact.geometry),
];
const _sareeBlouseClosure = [
  RawOption(
    'front_hook',
    'Front hook',
    StyleImpact.parameter,
    aliases: ['placket'],
    adds: ['placket_width'],
  ),
  RawOption(
    'front_button',
    'Front button',
    StyleImpact.parameter,
    adds: ['placket_width'],
  ),
  RawOption('back_hook', 'Back hook', StyleImpact.parameter),
  RawOption('back_zip', 'Back zip', StyleImpact.parameter),
  RawOption(
    'side_zip',
    'Side zip / hook',
    StyleImpact.parameter,
    aliases: ['side open'],
  ),
  RawOption(
    'dori_tie_back',
    'Dori tie-up',
    StyleImpact.parameter,
    aliases: ['tie'],
  ),
  RawOption('front_knot_tie', 'Front knot / tie', StyleImpact.parameter),
];
const _sareeBlouseLength = [
  RawOption('crop', 'Crop / short', StyleImpact.parameter, aliases: ['choli']),
  RawOption('regular', 'Regular', StyleImpact.parameter),
  RawOption('long', 'Long', StyleImpact.parameter, aliases: ['kurti length']),
  RawOption(
    'peplum',
    'Peplum',
    StyleImpact.geometry,
    adds: ['hip_round', 'peplum_length'],
  ),
  RawOption('jacket_length', 'Jacket', StyleImpact.geometry),
  RawOption(
    'high_low',
    'High-low',
    StyleImpact.parameter,
    adds: ['front_length'],
  ),
];
const _lehengaSilhouette = [
  RawOption(
    'straight',
    'Straight',
    StyleImpact.parameter,
    aliases: ['column'],
    adds: ['hip'],
  ),
  RawOption('a_line', 'A-line', StyleImpact.parameter),
  RawOption(
    'flared_circular',
    'Flared (circular)',
    StyleImpact.geometry,
    aliases: ['umbrella', '360'],
    adds: ['flare_angle'],
  ),
  RawOption(
    'cancan',
    'Double-flared (can-can)',
    StyleImpact.geometry,
    aliases: ['layered'],
  ),
  RawOption(
    'mermaid',
    'Mermaid / fishtail',
    StyleImpact.geometry,
    aliases: ['trumpet'],
    adds: ['hip', 'hip_depth', 'waist_to_knee'],
  ),
  RawOption(
    'panelled_kalidar',
    'Panelled (kalidar)',
    StyleImpact.geometry,
    aliases: ['kali'],
    adds: ['kali_count', 'ghera'],
  ),
  RawOption(
    'tiered',
    'Tiered',
    StyleImpact.geometry,
    aliases: ['frilled'],
    adds: ['tier_count'],
  ),
  RawOption(
    'gathered_ghagra',
    'Gathered ghagra',
    StyleImpact.parameter,
    aliases: ['chaniya'],
    adds: ['gather_ratio'],
  ),
  RawOption('ghagri_narrow', 'Ghagri (narrow)', StyleImpact.parameter),
  RawOption(
    'sharara',
    'Sharara',
    StyleImpact.geometry,
    adds: ['thigh', 'knee'],
  ),
  RawOption(
    'gharara',
    'Gharara',
    StyleImpact.geometry,
    adds: ['thigh', 'knee'],
  ),
];
const _lehengaWaistPosition = [
  RawOption('natural', 'Natural waist', StyleImpact.parameter),
  RawOption(
    'low',
    'Low / hip-hugging',
    StyleImpact.parameter,
    adds: ['hip_depth'],
  ),
  RawOption(
    'high_empire',
    'High / empire',
    StyleImpact.parameter,
    adds: ['underbust'],
  ),
];
const _lehengaLength = [
  RawOption('floor', 'Floor', StyleImpact.parameter, adds: ['heel_height']),
  RawOption('ankle', 'Ankle', StyleImpact.parameter),
  RawOption('short_calf', 'Short (calf)', StyleImpact.parameter),
];
const _lehengaTrail = [
  RawOption('none', 'No trail', StyleImpact.parameter),
  RawOption(
    'short_trail',
    'Short trail',
    StyleImpact.geometry,
    adds: ['trail_length'],
  ),
  RawOption(
    'long_trail',
    'Long trail',
    StyleImpact.geometry,
    adds: ['trail_length'],
  ),
];
const _lehengaClosure = [
  RawOption('drawstring', 'Drawstring (nada)', StyleImpact.parameter),
  RawOption('side_zip_hook', 'Side zip + hook', StyleImpact.parameter),
  RawOption('back_zip', 'Back zip', StyleImpact.parameter),
  RawOption('elastic', 'Elastic', StyleImpact.parameter),
  RawOption(
    'waistband_hooks',
    'Waistband with hooks',
    StyleImpact.parameter,
    aliases: ['patta'],
  ),
];
const _petticoatSilhouette = [
  RawOption(
    'a_line',
    'A-line',
    StyleImpact.parameter,
    aliases: ['2-panel'],
    adds: ['hip'],
  ),
  RawOption(
    'six_kali',
    '6 kali',
    StyleImpact.parameter,
    aliases: ['straight cut'],
  ),
  RawOption('eight_kali', '8 kali', StyleImpact.parameter),
  RawOption(
    'fishcut',
    'Fishcut',
    StyleImpact.geometry,
    aliases: ['mermaid'],
    adds: ['waist_to_hip', 'waist_to_knee'],
  ),
  RawOption(
    'layered_cancan',
    'Layered (can-can)',
    StyleImpact.geometry,
    adds: ['knee_length'],
  ),
  RawOption('shapewear', 'Shapewear (stretch)', StyleImpact.geometry),
];
const _petticoatClosure = [
  RawOption('drawstring', 'Drawstring (nada)', StyleImpact.parameter),
  RawOption('zip_waistband', 'Zip + waistband', StyleImpact.parameter),
  RawOption('hook_zip', 'Hook / zip', StyleImpact.parameter),
  RawOption('elastic', 'Elastic', StyleImpact.parameter),
];
const _petticoatLength = [
  RawOption('ankle', 'Ankle', StyleImpact.parameter),
  RawOption('floor', 'Floor', StyleImpact.parameter, adds: ['heel_height']),
];
const _petticoatSideSlit = [
  RawOption('none', 'No slit', StyleImpact.parameter),
  RawOption(
    'side_slit',
    'Side slit',
    StyleImpact.parameter,
    adds: ['slit_length'],
  ),
];
const _kameezSilhouette = [
  RawOption('straight', 'Straight', StyleImpact.parameter, adds: ['hip']),
  RawOption('a_line', 'A-line', StyleImpact.parameter, adds: ['hem_flare']),
  RawOption(
    'flared',
    'Flared',
    StyleImpact.parameter,
    aliases: ['fit-and-flare'],
    adds: ['hem_flare'],
  ),
  RawOption(
    'anarkali',
    'Anarkali',
    StyleImpact.geometry,
    aliases: ['frock', 'umbrella'],
    adds: ['chest_to_hem', 'panel_count', 'hem_width_per_panel'],
  ),
  RawOption(
    'kalidar',
    'Kalidar',
    StyleImpact.geometry,
    aliases: ['kali kurta'],
    adds: ['kali_count'],
  ),
  RawOption('umbrella_circular', 'Umbrella (circular)', StyleImpact.geometry),
  RawOption('angrakha', 'Angrakha', StyleImpact.geometry, aliases: ['wrap']),
  RawOption('empire', 'Empire', StyleImpact.geometry, adds: ['underbust']),
  RawOption('peplum', 'Peplum', StyleImpact.geometry, adds: ['peplum_length']),
  RawOption('tiered', 'Tiered', StyleImpact.geometry, adds: ['tier_count']),
  RawOption('gathered_yoke', 'Gathered / yoke', StyleImpact.geometry),
  RawOption('kaftan', 'Kaftan / loose', StyleImpact.parameter),
  RawOption(
    'princess_kurta',
    'Princess-cut kurta',
    StyleImpact.geometry,
    adds: ['apex_distance'],
  ),
  RawOption(
    'shirt_pathani',
    'Shirt / Pathani',
    StyleImpact.geometry,
    adds: ['neck_round'],
  ),
];
const _kameezLength = [
  RawOption('short_hip', 'Short (Punjabi)', StyleImpact.parameter),
  RawOption('tunic', 'Tunic (mid-thigh)', StyleImpact.parameter),
  RawOption('above_knee', 'Above knee', StyleImpact.parameter),
  RawOption('knee', 'Knee', StyleImpact.parameter),
  RawOption('calf', 'Calf', StyleImpact.parameter),
  RawOption('ankle', 'Ankle', StyleImpact.parameter),
  RawOption('floor', 'Floor', StyleImpact.parameter, adds: ['height']),
];
const _kameezHemShape = [
  RawOption('straight', 'Straight', StyleImpact.parameter),
  RawOption('curved', 'Curved (shirt-tail)', StyleImpact.parameter),
  RawOption(
    'high_low',
    'High-low',
    StyleImpact.parameter,
    adds: ['front_length', 'back_length'],
  ),
  RawOption('asymmetric', 'Asymmetric', StyleImpact.geometry),
  RawOption('tulip', 'Tulip', StyleImpact.geometry),
  RawOption(
    'long_back_trail',
    'Long back trail',
    StyleImpact.parameter,
    adds: ['trail_length'],
  ),
];
const _kameezSideSlit = [
  RawOption('none', 'No slit', StyleImpact.parameter),
  RawOption('side_slit', 'Side slits', StyleImpact.parameter),
  RawOption('high_slit', 'High slits', StyleImpact.parameter),
  RawOption('front_slit', 'Front slit', StyleImpact.parameter),
];
const _kameezOpening = [
  RawOption('pullover', 'Pullover', StyleImpact.parameter),
  RawOption('side_zip', 'Side zip', StyleImpact.parameter),
  RawOption('back_zip', 'Back zip', StyleImpact.parameter),
  RawOption('front_placket', 'Front placket (buttons)', StyleImpact.parameter),
  RawOption('neck_slit', 'Neck slit (keyhole placket)', StyleImpact.parameter),
];
const _kameezLayering = [
  RawOption('none', 'None', StyleImpact.parameter),
  RawOption('jacket', 'Jacket', StyleImpact.geometry),
  RawOption('cape', 'Cape', StyleImpact.geometry),
  RawOption('overlay', 'Overlay (double layer)', StyleImpact.geometry),
  RawOption('attached_dupatta', 'Attached dupatta', StyleImpact.geometry),
];
const _salwarBottomsType = [
  RawOption('salwar', 'Salwar (regular)', StyleImpact.parameter),
  RawOption(
    'patiala',
    'Patiala',
    StyleImpact.geometry,
    aliases: ['pattian wali', 'shahi'],
    adds: ['pleat_count'],
  ),
  RawOption(
    'churidar',
    'Churidar',
    StyleImpact.geometry,
    adds: ['thigh', 'knee', 'calf', 'ankle', 'crotch_depth', 'waist_to_floor'],
  ),
  RawOption('palazzo', 'Palazzo', StyleImpact.parameter, adds: ['hem_width']),
  RawOption(
    'sharara',
    'Sharara',
    StyleImpact.geometry,
    adds: ['thigh', 'knee'],
  ),
  RawOption(
    'gharara',
    'Gharara',
    StyleImpact.geometry,
    adds: ['thigh', 'knee'],
  ),
  RawOption('dhoti', 'Dhoti salwar', StyleImpact.geometry),
  RawOption('cigarette', 'Cigarette', StyleImpact.parameter, adds: ['ankle']),
  RawOption('straight_pant', 'Straight pant', StyleImpact.parameter),
  RawOption('afghani', 'Afghani', StyleImpact.geometry),
];
const _salwarBottomsWaist = [
  RawOption('drawstring', 'Drawstring (nada)', StyleImpact.parameter),
  RawOption('elastic', 'Elastic', StyleImpact.parameter),
  RawOption('side_zip', 'Side zip', StyleImpact.parameter),
  RawOption('waistband_hook', 'Waistband + hook', StyleImpact.parameter),
];
const _salwarBottomsLength = [
  RawOption('ankle_full', 'Full (to ankle)', StyleImpact.parameter),
  RawOption('cropped', 'Cropped', StyleImpact.parameter),
];

const kRawStyleData = <StyleGarment, List<RawAxis>>{
  StyleGarment.sareeBlouse: [
    RawAxis('construction', 'Construction', _sareeBlouseConstruction),
    RawAxis('padding', 'Padding', _sareeBlousePadding),
    RawAxis('front_neck', 'Front neck', _sareeBlouseFrontNeck),
    RawAxis('back_neck', 'Back neck', _sareeBlouseBackNeck),
    RawAxis('sleeve_length', 'Sleeve length', _sareeBlouseSleeveLength),
    RawAxis('sleeve_shape', 'Sleeve shape', _sareeBlouseSleeveShape),
    RawAxis('closure', 'Closure', _sareeBlouseClosure),
    RawAxis('length', 'Length', _sareeBlouseLength),
  ],
  StyleGarment.lehenga: [
    RawAxis('silhouette', 'Silhouette', _lehengaSilhouette),
    RawAxis('waist_position', 'Waist position', _lehengaWaistPosition),
    RawAxis('length', 'Length', _lehengaLength),
    RawAxis('trail', 'Trail', _lehengaTrail),
    RawAxis('closure', 'Closure', _lehengaClosure),
  ],
  StyleGarment.petticoat: [
    RawAxis('silhouette', 'Silhouette', _petticoatSilhouette),
    RawAxis('closure', 'Closure', _petticoatClosure),
    RawAxis('length', 'Length', _petticoatLength),
    RawAxis('side_slit', 'Side slit', _petticoatSideSlit),
  ],
  StyleGarment.kameez: [
    RawAxis('silhouette', 'Silhouette', _kameezSilhouette),
    RawAxis('front_neck', 'Front neck', [
      ..._sareeBlouseFrontNeck,
      RawOption('cowl', 'Cowl', StyleImpact.geometry),
      RawOption('one_shoulder', 'One-shoulder', StyleImpact.geometry),
    ], sharedFromBlouse: 15),
    RawAxis('sleeve_length', 'Sleeve length', [
      ..._sareeBlouseSleeveLength,
    ], sharedFromBlouse: 7),
    RawAxis('sleeve_shape', 'Sleeve shape', [
      ..._sareeBlouseSleeveShape,
      RawOption('kimono', 'Kimono', StyleImpact.geometry),
    ], sharedFromBlouse: 9),
    RawAxis('length', 'Length', _kameezLength),
    RawAxis('hem_shape', 'Hem shape', _kameezHemShape),
    RawAxis('side_slit', 'Side slit', _kameezSideSlit),
    RawAxis('opening', 'Opening', _kameezOpening),
    RawAxis('layering', 'Layering', _kameezLayering),
  ],
  StyleGarment.salwarBottoms: [
    RawAxis('type', 'Type', _salwarBottomsType),
    RawAxis('waist', 'Waist', _salwarBottomsWaist),
    RawAxis('length', 'Length', _salwarBottomsLength),
  ],
};
