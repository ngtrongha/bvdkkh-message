pub mod bootstrap;
pub mod memory;

pub use bootstrap::bootstrap_postgres_if_empty;
pub use memory::{AuthUserRecord, MemoryStore};
use sqlx::PgPool;
use std::sync::Arc;

#[derive(Clone)]
pub enum DataStore {
    Postgres(PgPool),
    Memory(Arc<MemoryStore>),
}

impl DataStore {
    pub fn pg_pool(&self) -> Option<&PgPool> {
        match self {
            Self::Postgres(pool) => Some(pool),
            Self::Memory(_) => None,
        }
    }
}
