---
title: Database Migrations
tags: [lesson, drizzle]
---

# Database Migrations

A made-up note with every element the **live preview** draws: *italic*, ***both***, ~~struck~~, ==highlighted==, `code`, a [link](https://example.org), a [[Wiki page]], https://example.org/bare, a footnote[^1] and another[^note], #tags and #nested/tag, <kbd>Ctrl</kbd>+<kbd>K</kbd>, H<sub>2</sub>O, x<sup>2</sup>.

<CommitMap packageManager="npm">
  <Commit id="try-the-cli">Start the lesson: the repo before any <u>schema</u> change</Commit>
</CommitMap>

Run `npx drizzle-kit generate --name add-notes-column --config drizzle.config.ts`, a code span long enough to wrap, then read on.

## Second level with `code`

### Third level

#### Fourth level

##### Fifth level

###### Sixth level

## Lists

- a bullet
  - nested once, with enough words to wrap onto a second line and show where a wrapped item's text hangs
    - nested twice
- tabbed, as Obsidian indents
	- a tab in
		- two tabs in
    - four spaces, one level
1. first
2. second
   1. second's first
10. tenth
- [ ] a task
- [x] a task done
  - [ ] a nested task with #todo

> A quote over
> two lines
>> and a nested one

> [!note] A note with its own title
> Its body, *styled* too, with `code` and a #tag.

> [!warning]
> No title: the type's name stands in.

> [!tip] A tip
> Use the **CLI** first.

> [!success] Done
> It ran.

> [!danger] Careful
> This drops the table.

> [!example] An example
> Like this one.

> [!quote] Someone said
> Something.

> [!faq]- Folded until its chevron is clicked
> Hidden body.

> [!abstract]+ Open, and it folds
> Shown body.

| Name | Size | Kind |
| :--- | ---: | :---: |
| shelf | 12 MB | `plugin` |
| dms | 3 MB | shell |

---

```js
const items = [1, 2, 3];
console.log(items.map(x => x * 2));
```

```
no language, no label
```

![A wallpaper next to the note](wallpaper.png)

Setext heading
--------------

A %%hidden comment%% between words, and an escaped \*star\*.

[^1]: The footnote's text.
[^note]: A named one, with a [link](https://example.org).
