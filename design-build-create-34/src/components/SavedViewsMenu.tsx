import React, { useEffect, useState } from 'react';
import { Bookmark, Check, Pencil, Trash2, Plus, Loader2 } from 'lucide-react';
import { Button } from '@/components/ui/button';
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from '@/components/ui/dropdown-menu';
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from '@/components/ui/dialog';
import { Input } from '@/components/ui/input';
import { toast } from '@/components/ui/use-toast';
import { supabase } from '@/lib/supabase';
import { useAuth } from '@/contexts/AuthContext';

export interface ViewConfig {
  dateRange: string;
  segment: string;
  active: string;
  device?: string;
  language?: string;
  sinceSignup?: string;
}

export interface SavedView {
  id: string;
  name: string;
  config: ViewConfig;
}

interface SavedViewsMenuProps {
  currentConfig: ViewConfig;
  onLoad: (config: ViewConfig) => void;
}

const SavedViewsMenu: React.FC<SavedViewsMenuProps> = ({ currentConfig, onLoad }) => {
  const { user } = useAuth();
  const [views, setViews] = useState<SavedView[]>([]);
  const [loading, setLoading] = useState(false);
  const [saveOpen, setSaveOpen] = useState(false);
  const [renameOpen, setRenameOpen] = useState(false);
  const [newName, setNewName] = useState('');
  const [target, setTarget] = useState<SavedView | null>(null);

  const fetchViews = async () => {
    if (!user) return;
    setLoading(true);
    const { data, error } = await supabase
      .from('saved_views')
      .select('id, name, config')
      .order('created_at', { ascending: false });
    if (!error && data) {
      setViews(data as SavedView[]);
    }
    setLoading(false);
  };

  useEffect(() => {
    fetchViews();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [user?.id]);

  const handleSave = async () => {
    if (!user) return;
    const name = newName.trim();
    if (!name) {
      toast({ title: 'Name required', description: 'Please enter a view name.' });
      return;
    }
    const { error } = await supabase.from('saved_views').insert({
      user_id: user.id,
      name,
      config: currentConfig,
    });
    if (error) {
      toast({ title: 'Could not save view', description: error.message });
      return;
    }
    toast({ title: 'View saved', description: `"${name}" has been saved.` });
    setSaveOpen(false);
    setNewName('');
    fetchViews();
  };

  const handleRename = async () => {
    if (!target) return;
    const name = newName.trim();
    if (!name) return;
    const { error } = await supabase
      .from('saved_views')
      .update({ name, updated_at: new Date().toISOString() })
      .eq('id', target.id);
    if (error) {
      toast({ title: 'Rename failed', description: error.message });
      return;
    }
    toast({ title: 'View renamed' });
    setRenameOpen(false);
    setTarget(null);
    setNewName('');
    fetchViews();
  };

  const handleDelete = async (view: SavedView) => {
    const { error } = await supabase.from('saved_views').delete().eq('id', view.id);
    if (error) {
      toast({ title: 'Delete failed', description: error.message });
      return;
    }
    toast({ title: 'View deleted', description: `"${view.name}" removed.` });
    fetchViews();
  };

  return (
    <>
      <DropdownMenu>
        <DropdownMenuTrigger asChild>
          <Button variant="outline" size="sm" className="gap-1.5">
            <Bookmark size={14} />
            Saved Views
            {views.length > 0 && (
              <span className="ml-1 text-[10px] bg-emerald-100 text-emerald-700 rounded-full px-1.5 py-0.5 font-semibold">
                {views.length}
              </span>
            )}
          </Button>
        </DropdownMenuTrigger>
        <DropdownMenuContent align="end" className="w-72">
          <DropdownMenuLabel className="flex items-center justify-between">
            <span>Saved Views</span>
            {loading && <Loader2 size={12} className="animate-spin text-slate-400" />}
          </DropdownMenuLabel>
          <DropdownMenuSeparator />
          <DropdownMenuItem
            onSelect={(e) => {
              e.preventDefault();
              setNewName('');
              setSaveOpen(true);
            }}
            className="gap-2 text-emerald-700 focus:text-emerald-700"
          >
            <Plus size={14} />
            Save current view
          </DropdownMenuItem>
          <DropdownMenuSeparator />
          {views.length === 0 && !loading && (
            <div className="px-2 py-3 text-xs text-slate-500 text-center">
              No saved views yet.
            </div>
          )}
          {views.map((v) => (
            <div
              key={v.id}
              className="flex items-center gap-1 px-2 py-1.5 hover:bg-slate-50 rounded-sm group"
            >
              <button
                onClick={() => {
                  onLoad(v.config);
                  toast({ title: 'View loaded', description: `"${v.name}" applied.` });
                }}
                className="flex-1 flex items-center gap-2 text-left text-sm text-slate-700 min-w-0"
              >
                <Check size={12} className="text-emerald-600 shrink-0" />
                <span className="truncate">{v.name}</span>
              </button>
              <button
                onClick={() => {
                  setTarget(v);
                  setNewName(v.name);
                  setRenameOpen(true);
                }}
                title="Rename"
                className="p-1 rounded hover:bg-slate-200 text-slate-500"
              >
                <Pencil size={12} />
              </button>
              <button
                onClick={() => handleDelete(v)}
                title="Delete"
                className="p-1 rounded hover:bg-red-100 text-red-500"
              >
                <Trash2 size={12} />
              </button>
            </div>
          ))}
        </DropdownMenuContent>
      </DropdownMenu>

      <Dialog open={saveOpen} onOpenChange={setSaveOpen}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Save current view</DialogTitle>
            <DialogDescription>
              Save this combination of date range, segment, and active tab for quick access.
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-3 py-2">
            <Input
              placeholder="e.g. Last 30 days · All Users · Feature Usage"
              value={newName}
              onChange={(e) => setNewName(e.target.value)}
              autoFocus
            />
            <div className="text-xs text-slate-500 space-y-1 bg-slate-50 rounded-md p-3">
              <div><span className="font-medium text-slate-700">Date Range:</span> {currentConfig.dateRange}</div>
              <div><span className="font-medium text-slate-700">Segment:</span> {currentConfig.segment}</div>
              <div><span className="font-medium text-slate-700">Tab:</span> {currentConfig.active}</div>
            </div>
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setSaveOpen(false)}>Cancel</Button>
            <Button onClick={handleSave}>Save view</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Dialog open={renameOpen} onOpenChange={setRenameOpen}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Rename view</DialogTitle>
          </DialogHeader>
          <Input
            value={newName}
            onChange={(e) => setNewName(e.target.value)}
            autoFocus
          />
          <DialogFooter>
            <Button variant="outline" onClick={() => setRenameOpen(false)}>Cancel</Button>
            <Button onClick={handleRename}>Save</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </>
  );
};

export default SavedViewsMenu;
