import React, { useState, useEffect } from 'react';
import { CalendarIcon, Filter } from 'lucide-react';
import { format, subDays } from 'date-fns';
import { DateRange } from 'react-day-picker';

import { cn } from '@/lib/utils';
import { Button } from '@/components/ui/button';
import { Calendar } from '@/components/ui/calendar';
import {
  Popover,
  PopoverContent,
  PopoverTrigger,
} from '@/components/ui/popover';
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select';

export interface DateRangeFilterProps {
  onDateRangeChange: (range: { from: Date; to: Date } | undefined) => void;
  defaultRange?: { from: Date; to: Date };
  className?: string;
}

const presets = [
  { label: '7 Days',  value: '7days',  days: 7 },
  { label: '14 Days', value: '14days', days: 14 },
  { label: '30 Days', value: '30days', days: 30 },
  { label: '60 Days', value: '60days', days: 60 },
  { label: '90 Days', value: '90days', days: 90 },
  { label: 'April 1st – 30th, 2026', value: 'april2026' },
];

// Default to last 7 days
const getDefault7DayRange = () => ({
  from: new Date(2026, 3, 1), to: new Date(2026, 3, 30) 
});

const DateRangeFilter: React.FC<DateRangeFilterProps> = ({
  onDateRangeChange,
  defaultRange,
  className,
}) => {
  // Initialize state with either the prop or a 7-day fallback so the UI is
  // already showing a valid range on first render.
  const initialRange = defaultRange ?? getDefault7DayRange();

  const [dateRange, setDateRange] = useState<DateRange | undefined>(initialRange);
  const [selectedPreset, setSelectedPreset] = useState<string>('april2026');

  // Apply the filter once on mount so the parent fires its query immediately.
  useEffect(() => {
    onDateRangeChange(initialRange);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const handlePresetChange = (value: string) => {
    setSelectedPreset(value);
    let range: DateRange | undefined;

    if (value === 'april2026') {
      range = { from: new Date(2026, 3, 1), to: new Date(2026, 3, 30) };
    } else if (value !== 'custom') {
      const preset = presets.find((p) => p.value === value);
      if (preset?.days) {
        range = { from: subDays(new Date(), preset.days), to: new Date() };
      }
    }

    if (range) {
      setDateRange(range);
      onDateRangeChange({ from: range.from!, to: range.to! });
    }
  };

  const handleCustomDateChange = (range: DateRange | undefined) => {
    setDateRange(range);
    setSelectedPreset('custom');
    if (range?.from && range?.to) {
      onDateRangeChange({ from: range.from, to: range.to });
    }
  };

  const formatDateRange = (range: DateRange | undefined) => {
    if (!range?.from) return 'Select date range';
    if (range.to) {
      return `${format(range.from, 'LLL dd, y')} - ${format(range.to, 'LLL dd, y')}`;
    }
    return format(range.from, 'LLL dd, y');
  };

  return (
    <div className={cn('flex items-center gap-2', className)}>
      <Select value={selectedPreset} onValueChange={handlePresetChange}>
        <SelectTrigger
          className={cn(
            'w-[180px]',
            'bg-emerald-950/60 border-emerald-800/60 text-slate-100',
            'hover:bg-emerald-900/60 focus:ring-emerald-500/40',
            'data-[placeholder]:text-slate-400'
          )}
        >
          <SelectValue placeholder="Select range" />
        </SelectTrigger>
        <SelectContent className="bg-emerald-950 border-emerald-800/60 text-slate-100">
          {presets.map((preset) => (
            <SelectItem
              key={preset.value}
              value={preset.value}
              className="focus:bg-emerald-800/60 focus:text-slate-50"
            >
              {preset.label}
            </SelectItem>
          ))}
          <SelectItem
            value="custom"
            className="focus:bg-emerald-800/60 focus:text-slate-50"
          >
            Custom Range
          </SelectItem>
        </SelectContent>
      </Select>

      {selectedPreset === 'custom' && (
        <Popover>
          <PopoverTrigger asChild>
            <Button
              variant="outline"
              className={cn(
                'w-[240px] justify-start text-left font-normal',
                'bg-emerald-950/60 border-emerald-800/60 text-slate-100',
                'hover:bg-emerald-900/60',
                !dateRange && 'text-slate-400'
              )}
            >
              <CalendarIcon className="mr-2 h-4 w-4" />
              {formatDateRange(dateRange)}
            </Button>
          </PopoverTrigger>
          <PopoverContent
            className="w-auto p-0 bg-emerald-950 border-emerald-800/60"
            align="start"
          >
            <Calendar
              initialFocus
              mode="range"
              defaultMonth={dateRange?.from}
              selected={dateRange}
              onSelect={handleCustomDateChange}
              numberOfMonths={2}
              className="text-slate-100"
            />
          </PopoverContent>
        </Popover>
      )}
    </div>
  );
};

export default DateRangeFilter;