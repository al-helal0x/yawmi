# -*- coding: utf-8 -*-
"""MANAGER ONLY. Regenerates every contract file from spec.py:  python build/generate_contracts.py"""
import pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).parent))
import spec
root = pathlib.Path(__file__).resolve().parent.parent
def w(p, s):
    f = root / p; f.parent.mkdir(parents=True, exist_ok=True); f.write_text(s, encoding="utf-8"); print("wrote", p)
w("contracts/schema.sql", spec.gen_sql())                       # full reference
w("supabase/migrations/0001_init.sql", spec.gen_sql(base=True))  # phase 1, never changes
w("supabase/migrations/0007_phase2_columns.sql", spec.gen_migration_p2())
w("supabase/migrations/0008_phase3_routines.sql", spec.gen_migration_p3())
w("supabase/migrations/0009_phase3_anchors.sql", spec.gen_migration_p3b())
w("supabase/migrations/0010_same_owner.sql", spec.gen_migration_p4())
w("supabase/migrations/0011_phase4_prayer.sql", spec.gen_migration_prayer())
w("supabase/migrations/0012_api_grants.sql", spec.gen_migration_grants())
w("supabase/migrations/0013_phase4_field.sql", spec.gen_migration_field())
w("contracts/entities.md", spec.gen_entities_md())
w("web/src/shared/types/entities.ts", spec.gen_ts_entities())
w("web/src/shared/types/enums.ts", spec.gen_ts_enums())
w("mobile/lib/shared/enums.dart", spec.gen_dart_enums())
w("mobile/lib/shared/models/models.dart", spec.gen_dart_models())
w("mobile/lib/shared/registry.dart", spec.gen_dart_registry())
w("supabase/migrations/0014_quran.sql", spec.gen_migration_quran())
w("supabase/migrations/0015_habits.sql", spec.gen_migration_habits())
w("supabase/migrations/0016_steps.sql", spec.gen_migration_steps())
w("web/src/shared/quran/data.ts", spec.gen_ts_quran())
w("mobile/lib/shared/quran_data.dart", spec.gen_dart_quran())
