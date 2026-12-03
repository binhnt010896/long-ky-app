import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { useState } from 'react';
import { describe, expect, it } from 'vitest';

import {
  AnniversaryField,
  CitationField,
  EventYearField,
  MultiPicker,
  citationFromJson,
  citationToJson,
  isHexColor,
  suggestYearDisplay,
  type Anniversary,
  type CitationValue,
  type EventYear,
} from './fields';

function Harness<T>({ initial, field }: { initial: T; field: (v: T, set: (v: T) => void) => React.ReactNode }) {
  const [v, setV] = useState(initial);
  return (
    <>
      {field(v, setV)}
      <output data-testid="value">{JSON.stringify(v)}</output>
    </>
  );
}
const value = () => JSON.parse(screen.getByTestId('value').textContent!);

describe('EventYearField (B10: the display follows the number until typed)', () => {
  it('suggests display text for dated / BCE / approximate / legend', () => {
    expect(suggestYearDisplay({ display: { vi: '', en: '' }, value: 938, approximate: false })).toEqual({ vi: '938', en: '938 CE' });
    expect(suggestYearDisplay({ display: { vi: '', en: '' }, value: -257, approximate: true })).toEqual({ vi: '≈ 257 TCN', en: '≈ 257 BCE' });
    expect(suggestYearDisplay({ display: { vi: '', en: '' }, value: null, approximate: false })).toEqual({ vi: 'Huyền sử', en: 'Legend' });
  });

  it('typing a year updates the display; after a hand edit it stops', async () => {
    const empty: EventYear = { display: { vi: '', en: '' }, value: null, approximate: false };
    render(<Harness initial={empty} field={(v, set) => <EventYearField value={v} onChange={set} />} />);
    await userEvent.click(screen.getByRole('checkbox', { name: /Has a numeric year/ }));
    await userEvent.clear(screen.getByLabelText('Year'));
    await userEvent.type(screen.getByLabelText('Year'), '257');
    await userEvent.click(screen.getByRole('checkbox', { name: 'BCE' }));
    await userEvent.click(screen.getByRole('checkbox', { name: '≈ approximate' }));
    expect(value()).toEqual({ display: { vi: '≈ 257 TCN', en: '≈ 257 BCE' }, value: -257, approximate: true });
    await userEvent.clear(screen.getByRole('textbox', { name: 'Year shown (en)' }));
    await userEvent.type(screen.getByRole('textbox', { name: 'Year shown (en)' }), 'c. 257 BC');
    await userEvent.type(screen.getByLabelText('Year'), '0');
    expect(value()).toMatchObject({ value: -2570, display: { en: 'c. 257 BC' } });
  });

  it('an existing display is never overwritten', async () => {
    render(<Harness initial={{ display: { vi: 'Năm 938', en: '' }, value: 938, approximate: false } as EventYear} field={(v, set) => <EventYearField value={v} onChange={set} />} />);
    await userEvent.type(screen.getByLabelText('Year'), '1');
    expect(value()).toMatchObject({ value: 9381, display: { vi: 'Năm 938' } });
  });
});

describe('AnniversaryField', () => {
  it('off → null; on → month/day/calendar; a bad day becomes 0 for validation to catch', async () => {
    render(<Harness<Anniversary | null> initial={null} field={(v, set) => <AnniversaryField value={v} onChange={set} />} />);
    expect(value()).toBeNull();
    await userEvent.click(screen.getByRole('checkbox', { name: /Remembered on a day/ }));
    await userEvent.type(screen.getByLabelText('Anniversary day'), '10');
    await userEvent.selectOptions(screen.getByLabelText('Anniversary month'), '3');
    await userEvent.click(screen.getByRole('radio', { name: 'Lunar' }));
    expect(value()).toEqual({ month: 3, day: 10, calendar: 'lunar' });
    await userEvent.clear(screen.getByLabelText('Anniversary day'));
    await userEvent.type(screen.getByLabelText('Anniversary day'), 'x');
    expect(value().day).toBe(0);
    await userEvent.click(screen.getByRole('checkbox', { name: /Remembered on a day/ }));
    expect(value()).toBeNull();
  });
});

describe('CitationField', () => {
  it('round-trips and omits empty optionals', async () => {
    expect(citationToJson(citationFromJson({ work: 'W', section: { vi: 'Q.1' }, author: 'Ngô Sĩ Liên' }))).toEqual({ work: 'W', author: 'Ngô Sĩ Liên', section: { vi: 'Q.1', en: '' } });
    expect(citationToJson(citationFromJson(null))).toEqual({ work: '' });
    render(<Harness<CitationValue> initial={citationFromJson({})} field={(v, set) => <CitationField label="Citation" value={v} onChange={set} />} />);
    expect(screen.getByLabelText(/^Work/)).toHaveAttribute('aria-invalid', 'true');
    await userEvent.type(screen.getByLabelText(/^Work/), 'Toàn thư');
    await userEvent.type(screen.getByLabelText('Author'), 'A');
    expect(citationToJson(value())).toEqual({ work: 'Toàn thư', author: 'A' });
  });
});

describe('MultiPicker (B4)', () => {
  const options = Array.from({ length: 60 }, (_, i) => ({ id: `e${i}`, label: `Sự kiện ${i}` }));
  it('chosen items show first as removable chips even past the result cap', async () => {
    render(<Harness<string[]> initial={['e59']} field={(v, set) => <MultiPicker label="Related" options={options} selected={v} onChange={set} suggestions={['e1', 'e2']} limit={5} />} />);
    expect(screen.getByRole('button', { name: 'Remove Sự kiện 59' })).toBeInTheDocument();
    expect(screen.getAllByRole('option')).toHaveLength(2);
    await userEvent.type(screen.getByRole('searchbox'), 'su kien');
    expect(screen.getAllByRole('option')).toHaveLength(5);
    await userEvent.click(screen.getByRole('option', { name: 'Sự kiện 0' }));
    expect(value()).toEqual(['e59', 'e0']);
    await userEvent.click(screen.getByRole('button', { name: 'Remove Sự kiện 59' }));
    expect(value()).toEqual(['e0']);
    await userEvent.clear(screen.getByRole('searchbox'));
    await userEvent.type(screen.getByRole('searchbox'), 'zzz');
    expect(screen.getByText('Nothing matches “zzz”.')).toBeInTheDocument();
  });
});

it('isHexColor', () => {
  expect(isHexColor('#5f8f74')).toBe(true);
  expect(isHexColor('#5f8f7')).toBe(false);
  expect(isHexColor('5f8f74')).toBe(false);
});
