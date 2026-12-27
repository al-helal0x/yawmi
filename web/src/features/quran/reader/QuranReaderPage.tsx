// Member 3 (round N) — /quran/read: the index, or one mushaf page (?page=N).
import { useSearchParams } from 'react-router-dom';
import MushafIndex from './MushafIndex';
import MushafPage from './MushafPage';
import { pageInfo, parsePage } from './pages';

export default function QuranReaderPage() {
  const [params] = useSearchParams();
  const page = parsePage(params.get('page'));
  const info = page === null ? null : pageInfo(page);
  return info ? <MushafPage info={info} /> : <MushafIndex />;
}
