import type { SupabaseClient } from '@supabase/supabase-js';
import { useState, type FormEvent } from 'react';
import { DishEditor } from './DishEditor';
import { DishImage, FoodTypeSwitch, ofType, Switch, VegMark, type FoodType } from './shared/ui';
import { photoUrl, rupees, type Category, type Dish, type DishInput } from './menu';
import { useMenu, type MenuActions } from './useMenu';
import { ErrorText } from './ui';

export function MenuPage({ db }: { db: SupabaseClient }) {
  const { state, reload, actions } = useMenu(db);
  const [type, setType] = useState<FoodType>('all');

  if (state.status === 'loading') return <p role="status">Loading the menu…</p>;
  if (state.status === 'error') {
    return (
      <section className="panel">
        <ErrorText>Could not load the menu.</ErrorText>
        <button onClick={() => void reload()}>Try again</button>
      </section>
    );
  }

  const { categories, dishes } = state.menu;
  return (
    <div className="menu">
      <div className="menu-top">
        <p className="menu-lead">
          <b>What can you cook right now?</b> <span className="muted">Switch a dish off when it runs out.</span>
        </p>
        <FoodTypeSwitch value={type} onChange={setType} />
      </div>
      {categories.length === 0 && <p className="muted">Add a category, such as Thali or Snacks, to begin.</p>}
      {categories.map((category) => (
        <CategoryBlock
          key={category.id}
          db={db}
          category={category}
          categories={categories}
          dishes={dishes.filter((d) => d.category_id === category.id)}
          type={type}
          actions={actions}
        />
      ))}
      <AddCategory categories={categories} actions={actions} />
    </div>
  );
}

function AddCategory({ categories, actions }: { categories: Category[]; actions: MenuActions }) {
  const [name, setName] = useState('');
  const [busy, setBusy] = useState(false);
  return (
    <form
      className="add-category"
      onSubmit={async (event) => {
        event.preventDefault();
        if (!name.trim()) return;
        setBusy(true);
        if (await actions.addCategory(name, categories)) setName('');
        setBusy(false);
      }}
    >
      <input placeholder="New category name" maxLength={50} value={name} onChange={(e) => setName(e.target.value)} />
      <button disabled={busy || !name.trim()}>Add category</button>
    </form>
  );
}

function CategoryBlock({
  db,
  category,
  categories,
  dishes,
  type,
  actions,
}: {
  db: SupabaseClient;
  category: Category;
  categories: Category[];
  dishes: Dish[];
  type: FoodType;
  actions: MenuActions;
}) {
  const [editing, setEditing] = useState<Dish | 'new' | null>(null);
  const [renaming, setRenaming] = useState(false);
  const [draft, setDraft] = useState(category.name);

  const save = (dish: Dish | null) => (input: DishInput) =>
    dish ? actions.updateDish(dish.id, input) : actions.addDish(input, dishes);

  const submitRename = async (e: FormEvent) => {
    e.preventDefault();
    const next = draft.trim();
    if (next && next !== category.name) {
      if (await actions.renameCategory(category.id, next)) setRenaming(false);
    } else {
      setRenaming(false);
    }
  };

  return (
    <section className={`category ${category.is_hidden ? 'hidden-cat' : ''}`}>
      <header className="category-head">
        {renaming ? (
          <form className="cat-rename" onSubmit={submitRename}>
            <input autoFocus value={draft} maxLength={50} onChange={(e) => setDraft(e.target.value)} />
            <button className="quiet small" type="submit">Save</button>
            <button
              className="quiet small"
              type="button"
              onClick={() => {
                setDraft(category.name);
                setRenaming(false);
              }}
            >
              Cancel
            </button>
          </form>
        ) : (
          <>
            <h2>{category.name}</h2>
            {category.is_hidden && <span className="tag">Hidden</span>}
            <div className="spacer" />
            <button className="quiet small" onClick={() => { setDraft(category.name); setRenaming(true); }}>
              Rename
            </button>
            <button className="quiet small" onClick={() => void actions.setCategoryHidden(category.id, !category.is_hidden)}>
              {category.is_hidden ? 'Show' : 'Hide'}
            </button>
            {dishes.length === 0 && (
              <button
                className="danger small"
                onClick={() => {
                  if (confirm(`Delete the empty category "${category.name}"?`)) void actions.deleteCategory(category.id);
                }}
              >
                Delete
              </button>
            )}
          </>
        )}
      </header>

      <div className="tiles">
      {dishes.map((dish, index) => ofType(type, dish.is_veg) && (
        <DishRow
          key={dish.id}
          db={db}
          dish={dish}
          first={index === 0 || type !== 'all'}
          last={index === dishes.length - 1 || type !== 'all'}
          actions={actions}
          siblings={dishes}
          onEdit={() => setEditing(dish)}
        />
      ))}
        <button className="add-dish" onClick={() => setEditing('new')}>
          Add a dish to {category.name}
        </button>
      </div>

      {editing && (
        <DishEditor
          db={db}
          categories={categories}
          dish={editing === 'new' ? null : editing}
          defaultCategoryId={category.id}
          onSave={save(editing === 'new' ? null : editing)}
          onDelete={editing === 'new' ? undefined : () => actions.deleteDish(editing.id)}
          onClose={() => setEditing(null)}
        />
      )}
    </section>
  );
}

function DishRow({
  db,
  dish,
  first,
  last,
  actions,
  siblings,
  onEdit,
}: {
  db: SupabaseClient;
  dish: Dish;
  first: boolean;
  last: boolean;
  actions: MenuActions;
  siblings: Dish[];
  onEdit: () => void;
}) {
  const onSale = !dish.is_sold_out;
  return (
    <article className={`panel tile ${onSale ? '' : 'out'} ${dish.is_hidden ? 'dish-hidden' : ''}`} aria-label={dish.name}>
      <DishImage name={dish.name} isVeg={dish.is_veg} photo={photoUrl(db, dish.photo_path)} />
      <div className="tile-text">
        <h3>
          <VegMark veg={dish.is_veg} />
          <span>{dish.name}</span>
        </h3>
        <p>
          <b>₹{rupees(dish.price_paise)}</b>
          {dish.is_special && <span className="tag">Special</span>}
          {dish.is_hidden && <span className="tag">Hidden</span>}
        </p>
      </div>
      <div className="tile-sale">
        <span className={onSale ? 'paid' : 'unpaid'}>{onSale ? 'On sale' : 'Sold out'}</span>
        <Switch on={onSale} label={`${dish.name} on sale`} onChange={(on) => void actions.updateDish(dish.id, { is_sold_out: !on })} />
      </div>
      <div className="tile-acts">
        <button className="quiet small" onClick={onEdit}>Edit</button>
        <button className="quiet small" onClick={() => void actions.updateDish(dish.id, { is_hidden: !dish.is_hidden })}>
          {dish.is_hidden ? 'Show' : 'Hide'}
        </button>
        <button className="quiet small icon" aria-label="Move up" disabled={first} onClick={() => void actions.moveDish(siblings, dish.id, -1)}>←</button>
        <button className="quiet small icon" aria-label="Move down" disabled={last} onClick={() => void actions.moveDish(siblings, dish.id, 1)}>→</button>
      </div>
    </article>
  );
}
