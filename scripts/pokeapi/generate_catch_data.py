import csv, json, sys

source, forms_path, tables_path, output = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
FORM_ALIASES = {'ice-rider': 'ice', 'shadow-rider': 'shadow', 'four': 'family-of-four'}
MOON_STONE = 'moon-stone'
HP_OFFSET, CATCH_RATE_OFFSET = 0, 8
GAME_TABLES = {
    'rs': (28, 386, ['Ruby', 'Sapphire']),
    'e': (28, 386, ['Emerald']),
    'fr': (28, 386, ['FireRed']),
    'lg': (28, 386, ['LeafGreen']),
    'dp': (44, 493, ['Diamond', 'pearl']),
    'pt': (44, 493, ['Platinum']),
    'hgss': (44, 493, ['HeartGold', 'SoulSilver']),
    'bw': (60, 649, ['Black', 'White']),
    'b2w2': (76, 649, ['Black 2', 'White 2']),
    'xy': (64, 721, ['X', 'Y']),
    'ao': (80, 721, ['Omega Ruby', 'Alpha Sapphire']),
    'sm': (84, 802, ['Sun', 'Moon']),
    'uu': (84, 807, ['Ultra Sun', 'Ultra Moon']),
    'swsh': (176, 898, ['Sword', 'Shield']),
    'bdsp': (68, 493, ['Brilliant Diamond', 'Shining Pearl']),
    'sv': (80, 1025, ['Scarlet', 'Violet']),
}


def rows(name):
    return list(csv.DictReader(open(f'{source}/{name}.csv', encoding='utf-8')))


species = {int(r['id']): r for r in rows('pokemon_species')}
pokemon = rows('pokemon')
pokemon_by_id = {r['id']: r for r in pokemon}
pokemon_id_by_identifier = {r['identifier']: r['id'] for r in pokemon}
default_id_of_species = {int(r['species_id']): r['id'] for r in pokemon if r['is_default'] == '1'}
type_names = {r['id']: r['identifier'] for r in rows('types')}
types_of = {}
for r in sorted(rows('pokemon_types'), key=lambda r: int(r['slot'])):
    types_of.setdefault(r['pokemon_id'], []).append(type_names[r['type_id']])

moon_stone_id = next(r['id'] for r in rows('items') if r['identifier'] == MOON_STONE)
moon_stone_chains = {species[int(r['evolved_species_id'])]['evolution_chain_id'] for r in rows('pokemon_evolution') if r['trigger_item_id'] == moon_stone_id}
moon_stone_family = {species_id for species_id, row in species.items() if row['evolution_chain_id'] in moon_stone_chains}


def read_game_catch_rates():
    rates = {}
    for table, (entry_size, last_species, games) in GAME_TABLES.items():
        data = open(f'{tables_path}/personal_{table}', 'rb').read()
        assert len(data) % entry_size == 0, f'personal_{table} has an unexpected entry size'
        for species_id in range(1, last_species + 1):
            entry = data[species_id * entry_size:(species_id + 1) * entry_size]
            if entry[HP_OFFSET] > 0:
                rates.setdefault(species_id, {}).update({game: entry[CATCH_RATE_OFFSET] for game in games})
    return rates


def describe(pokemon_id):
    return {'types': types_of.get(pokemon_id, []), 'weight': int(pokemon_by_id[pokemon_id]['weight'])}


def find_form_pokemon_id(species_identifier, form_id):
    form = FORM_ALIASES.get(form_id, form_id)
    exact = pokemon_id_by_identifier.get(f'{species_identifier}-{form}')
    if exact:
        return exact
    prefixed = sorted(identifier for identifier in pokemon_id_by_identifier if identifier.startswith(f'{species_identifier}-{form}-'))
    return pokemon_id_by_identifier[prefixed[0]] if prefixed else None


forms_of = {entry['number']: [form['id'] for form in entry['forms']] for entry in json.load(open(forms_path, encoding='utf-8'))}

game_catch_rates = read_game_catch_rates()
entries = []
for species_id, default_id in sorted(default_id_of_species.items()):
    number = species_id - 1
    standard = describe(default_id)
    entry = {'number': number, 'catchRate': int(species[species_id]['capture_rate']), **standard}
    if species_id in moon_stone_family:
        entry['moonStoneFamily'] = True
    differing_rates = {game: rate for game, rate in game_catch_rates.get(species_id, {}).items() if rate != entry['catchRate']}
    if differing_rates:
        entry['catchRatesByGame'] = differing_rates
    differing_forms = {}
    for form_id in forms_of.get(number, []):
        form_pokemon_id = find_form_pokemon_id(species[species_id]['identifier'], form_id)
        if form_pokemon_id is not None and describe(form_pokemon_id) != standard:
            differing_forms[form_id] = describe(form_pokemon_id)
    if differing_forms:
        entry['forms'] = differing_forms
    entries.append(entry)

json.dump(entries, open(output, 'w', encoding='utf-8'), separators=(',', ':'))
print(f'{len(entries)} species, {sum(1 for e in entries if "forms" in e)} with forms that change types or weight, '
      f'{sum(1 for e in entries if "catchRatesByGame" in e)} with catch rates that differ between games, '
      f'{len(moon_stone_family)} in a Moon Stone evolution line')
