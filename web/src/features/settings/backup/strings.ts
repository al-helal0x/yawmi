// OWNER: Member 2 — Arabic strings for the backup section.
import { TABLE_LABEL_AR } from './tableSpec';
import type { TableName } from '@/shared/types/entities';

export const strings = {
  title: 'النسخ الاحتياطي والبيانات',
  intro: 'نسخة JSON كاملة لنقل بياناتك أو استعادتها، وCSV لفتح الجداول في Excel.',
  privacyNote: 'الملف يحوي بياناتك الشخصية (موقعك، نومك، يومياتك…)، فاحفظه في مكان آمن.',
  exportJson: 'تصدير نسخة كاملة (JSON)',
  exportCsv: 'تصدير جدول (CSV)',
  exportCsvPick: 'اختر الجدول',
  exportCsvBtn: 'تصدير CSV',
  exporting: 'جارٍ التصدير…',
  exported: (name: string) => `تم تنزيل ${name} ✓`,
  exportFailed: 'تعذّر التصدير، حاول مرة أخرى.',
  demoNote: 'في وضع العرض يشمل التصدير ما في الذاكرة فقط (دون المحذوف).',
  csvNote: 'ملف CSV لا يتضمن الصفوف المحذوفة.',
  importTitle: 'استيراد',
  importHint: 'ملف JSON (نسخة «يومي») أو CSV للأفكار بالأعمدة:',
  importCsvCols: 'title, body, kind, status, tags, link_url',
  chooseFile: 'اختر ملفاً للاستيراد',
  includeSettings: 'استيراد الإعدادات أيضاً',
  includeSettingsHint: 'يستبدل إعداداتك الحالية إن كان الملف أحدث. الإعدادات لا تُستورد افتراضياً.',
  reading: 'جارٍ قراءة الملف…',
  csvAsIdeas: 'ملف CSV: سيُستورد كأفكار.',
  previewTitle: 'معاينة قبل الاستيراد',
  previewNothing: 'لا يوجد شيء جديد لاستيراده من هذا الملف.',
  willWrite: (n: number) => `سيُكتب ${n} صف.`,
  confirm: 'تأكيد الاستيراد',
  cancel: 'إلغاء',
  applying: (d: number, t: number) => `جارٍ الاستيراد… ${d} من ${t}`,
  reportTitle: 'تقرير الاستيراد',
  reportDone: 'اكتمل الاستيراد ✓',
  reportPartial: (table: string, n: number) => `توقف الاستيراد عند جدول «${table}». كُتب ${n} صف حتى الآن، ويمكنك إعادة المحاولة (الصفوف المكتوبة لن تتكرر).`,
  reportError: (e: string) => `السبب: ${e}`,
  close: 'تم',
  cols: { table: 'الجدول', new: 'جديد', updated: 'محدَّث', skipped: 'متخطى', invalid: 'غير صالح' },
  strippedColumns: (c: string[]) => `أعمدة تم تجاهلها: ${c.join('، ')}`,
  warningsTitle: 'تنبيهات',
  readFailed: 'تعذّرت قراءة الملف.',
  loadLocalFailed: 'تعذّر قراءة بياناتك الحالية لمقارنتها، حاول مرة أخرى.',
  csvNoTitle: 'ملف CSV بلا عمود title، لا يمكن استيراده.',
  csvEmpty: 'ملف CSV فارغ.',
  demoMergeNote: 'في وضع العرض لا تُقارَن الصفوف المحذوفة محلياً.',
} as const;

/** Arabic text for the machine-readable warnings produced by planImport / csvToIdeasBackup. */
export function describeWarning(w: string): string {
  const [kind, ...rest] = w.split(':');
  const label = (t: string) => TABLE_LABEL_AR[t as TableName] ?? t;
  switch (kind) {
    case 'unknown_table': return `جدول غير معروف تم تجاهله: ${rest.join(':')}`;
    case 'invalid_table': return `بيانات جدول «${label(rest[0])}» غير صالحة وتم تجاهلها`;
    case 'fk_nulled': {
      const count = rest[rest.length - 1];
      const [t, col] = rest.slice(0, -1).join(':').split('.');
      return `${count} صف في «${label(t)}» كان يشير إلى عنصر غير موجود (${col}) فتُرك فارغاً`;
    }
    case 'csv_ignored_column': return `عمود غير مدعوم تم تجاهله: ${rest.join(':')}`;
    default: return w;
  }
}
