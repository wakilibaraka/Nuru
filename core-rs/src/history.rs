// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! Undo/redo: snapshots of the project. The project is plain data, so a
//! snapshot is a cheap clone and every edit is undoable the same way the
//! upstream GTK window did it in memory.

use crate::project::Project;

/// How many steps back a project can go.
pub const DEFAULT_LIMIT: usize = 100;

#[derive(Clone, Debug)]
pub struct History {
    past: Vec<Project>,
    future: Vec<Project>,
    pending: Option<Project>,
    limit: usize,
}

impl Default for History {
    fn default() -> Self {
        History::new(DEFAULT_LIMIT)
    }
}

impl History {
    pub fn new(limit: usize) -> History {
        History {
            past: Vec::new(),
            future: Vec::new(),
            pending: None,
            limit: limit.max(1),
        }
    }

    /// Remember the state before a change. Clears the redo stack.
    /// No-op while a coalesced undo transaction is open.
    pub fn record(&mut self, before: &Project) {
        if self.pending.is_some() {
            return;
        }
        self.past.push(before.clone());
        while self.past.len() > self.limit {
            self.past.remove(0);
        }
        self.future.clear();
    }

    /// Begin a coalesced undo transaction (e.g. continuous drag or slider scrub).
    pub fn begin_transaction(&mut self, before: &Project) {
        if self.pending.is_none() {
            self.pending = Some(before.clone());
        }
    }

    /// Commit an open undo transaction as a single history step iff state changed.
    pub fn end_transaction(&mut self, current: &Project) -> bool {
        let Some(before) = self.pending.take() else {
            return false;
        };
        if &before == current {
            return false;
        }
        self.past.push(before);
        while self.past.len() > self.limit {
            self.past.remove(0);
        }
        self.future.clear();
        true
    }

    /// Abort an open undo transaction and restore the project to its pre-drag state.
    pub fn cancel_transaction(&mut self, current: &mut Project) -> bool {
        let Some(before) = self.pending.take() else {
            return false;
        };
        *current = before;
        true
    }

    pub fn in_transaction(&self) -> bool {
        self.pending.is_some()
    }

    /// Step back. False when there is nothing to undo.
    pub fn undo(&mut self, current: &mut Project) -> bool {
        let Some(prev) = self.past.pop() else {
            return false;
        };
        self.future.push(std::mem::replace(current, prev));
        true
    }

    /// Step forward again. False when there is nothing to redo.
    pub fn redo(&mut self, current: &mut Project) -> bool {
        let Some(next) = self.future.pop() else {
            return false;
        };
        self.past.push(std::mem::replace(current, next));
        while self.past.len() > self.limit {
            self.past.remove(0);
        }
        true
    }

    pub fn undo_target(&self) -> Option<&Project> {
        self.past.last()
    }

    pub fn redo_target(&self) -> Option<&Project> {
        self.future.last()
    }

    pub fn can_undo(&self) -> bool {
        !self.past.is_empty()
    }

    pub fn can_redo(&self) -> bool {
        !self.future.is_empty()
    }

    pub fn undo_depth(&self) -> usize {
        self.past.len()
    }

    pub fn redo_depth(&self) -> usize {
        self.future.len()
    }

    pub fn clear(&mut self) {
        self.past.clear();
        self.future.clear();
        self.pending = None;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn named(name: &str) -> Project {
        let mut p = Project::default();
        p.name = name.into();
        p
    }

    #[test]
    fn undo_and_redo_round_trip() {
        let mut p = named("v1");
        let mut h = History::default();
        assert!(!h.undo(&mut p));
        assert!(!h.redo(&mut p));

        let before = p.clone();
        p.name = "v2".into();
        h.record(&before);
        assert!(h.can_undo());
        assert_eq!(h.undo_depth(), 1);

        assert!(h.undo(&mut p));
        assert_eq!(p.name, "v1");
        assert!(h.can_redo());

        assert!(h.redo(&mut p));
        assert_eq!(p.name, "v2");
        assert!(!h.can_redo());
    }

    #[test]
    fn a_new_edit_clears_redo() {
        let mut p = named("v1");
        let mut h = History::default();
        let a = p.clone();
        p.name = "v2".into();
        h.record(&a);
        h.undo(&mut p);
        assert!(h.can_redo());

        let b = p.clone();
        p.name = "v3".into();
        h.record(&b);
        assert!(!h.can_redo());
        assert!(h.undo(&mut p));
        assert_eq!(p.name, "v1");
    }

    #[test]
    fn old_steps_fall_off_at_the_limit() {
        let mut p = named("v0");
        let mut h = History::new(2);
        for i in 1..=5 {
            let before = p.clone();
            p.name = format!("v{i}");
            h.record(&before);
        }
        assert_eq!(h.undo_depth(), 2);
        assert!(h.undo(&mut p));
        assert!(h.undo(&mut p));
        assert_eq!(p.name, "v3");
        assert!(!h.undo(&mut p));
    }
}
