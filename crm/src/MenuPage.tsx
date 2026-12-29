import type { SupabaseClient } from '@supabase/supabase-js';
import { useState, type FormEvent } from 'react';
import { DishEditor } from './DishEditor';
import { photoUrl, rupees, type Category, type Dish, type DishInput } from './menu';
import { useMenu, type MenuActions } from './useMenu';
import { ErrorText } from './ui';

export function MenuPage({ db }: { db: SupabaseClient }) {
  const { state, reload, actions } = useMenu(db);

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
      <AddCategory categories={categories} actions={actions} />
      {categories.length === 0 && <p className="muted">Add a category, such as Thali or Snacks, to begin.</p>}
      {categories.map((category) => (
        <CategoryBlock
          key={category.id}
          db={db}
          category={category}
          categories={categories}
          dishes={dishes.filter((d) => d.category_id === category.id)}
          actions={actions}
        />
      ))}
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
  actions,
}: {
  db: SupabaseClient;
  category: Category;
  categories: Category[];
  dishes: Dish[];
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
    <section className={`panel category ${category.is_hidden ? 'hidden-cat' : ''}`}>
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
            <button className="quiet" onClick={() => { setDraft(category.name); setRenaming(true); }}>
              Rename
            </button>
            <button className="quiet" onClick={() => void actions.setCategoryHidden(category.id, !category.is_hidden)}>
              {category.is_hidden ? 'Show' : 'Hide'}
            </button>
            {dishes.length === 0 && (
              <button
                className="quiet danger"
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

      {dishes.map((dish, index) => (
        <DishRow
          key={dish.id}
          db={db}
          dish={dish}
          first={index === 0}
          last={index === dishes.length - 1}
          actions={actions}
          siblings={dishes}
          onEdit={() => setEditing(dish)}
        />
      ))}

      <button className="add-dish" onClick={() => setEditing('new')}>+ Add dish to {category.name}</button>

      {editing && (
        <DishEditor
          db={db}
          categories={categories}
          dish={editing === 'new' ? null : editing}
          defaultCategoryId={category.id}
          onSave={save(editing === 'new' ? null : editing)}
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
  const photo = photoUrl(db, dish.photo_path);
  return (
    <div className={`dish ${dish.is_hidden ? 'dish-hidden' : ''}`}>
      <div className="thumb" aria-hidden="true">
        {photo ? <img src={photo} alt="" /> : <span className={dish.is_veg ? 'veg' : 'nonveg'} />}
      </div>
      <div className="dish-text">
        <div className="dish-name">
          <span className={dish.is_veg ? 'dot veg' : 'dot nonveg'} aria-label={dish.is_veg ? 'Vegetarian' : 'Non-vegetarian'} />
          {dish.name}
          {dish.is_special && <span className="tag special">Special</span>}
          {dish.is_sold_out && <span className="tag">Sold out</span>}
          {dish.is_hidden && <span className="tag">Hidden</span>}
        </div>
        <div className="muted">₹{rupees(dish.price_paise)}</div>
      </div>
      <div className="dish-buttons">
        <button
          className={dish.is_sold_out ? 'quiet' : 'quiet strong'}
          onClick={() => void actions.updateDish(dish.id, { is_sold_out: !dish.is_sold_out })}
        >
          {dish.is_sold_out ? 'Back in stock' : 'Sold out'}
        </button>
        <button className="icon" aria-label="Move up" disabled={first} onClick={() => void actions.moveDish(siblings, dish.id, -1)}>↑</button>
        <button className="icon" aria-label="Move down" disabled={last} onClick={() => void actions.moveDish(siblings, dish.id, 1)}>↓</button>
        <button className="quiet" onClick={() => void actions.updateDish(dish.id, { is_hidden: !dish.is_hidden })}>
          {dish.is_hidden ? 'Show' : 'Hide'}
        </button>
        <button className="quiet" onClick={onEdit}>Edit</button>
      </div>
    </div>
  );
}
