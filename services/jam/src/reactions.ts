import { type SongReaction, type SongReactionState, songReactionIds } from './protocol';

type Selection = {
  memberId: string; reaction: SongReaction | null; version: number; commandId: string;
};
export type RoomReactions = { roundId: string; selections: Selection[] };

export function isSongReaction(value: unknown): value is SongReaction {
  return songReactionIds.some((reaction) => reaction === value);
}

export function reactionCounts(reactions: RoomReactions | null): SongReactionState['counts'] {
  const counts: SongReactionState['counts'] = {};
  for (const { reaction } of reactions?.selections ?? []) {
    if (reaction) counts[reaction] = (counts[reaction] ?? 0) + 1;
  }
  return counts;
}

export function reactionView(roundId: string, entryId: string, memberId: string | undefined,
                             reactions: RoomReactions | null,
                             counts = reactionCounts(reactions)): SongReactionState {
  const own = reactions?.selections.find((item) => item.memberId === memberId);
  return { roundId, entryId, counts, selected: own?.reaction ?? null, version: own?.version ?? 0 };
}
