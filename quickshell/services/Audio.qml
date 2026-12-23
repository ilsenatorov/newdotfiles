pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    // Reads 0/false until PwObjectTracker below has bound the node.
    readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
    readonly property string sinkName: sink ? root.nodeLabel(sink) : ""
    readonly property bool micMuted: source && source.audio ? source.audio.muted : false

    // Sorted, because Pipewire's add-order shuffles; isStream nodes are per-app playback, not devices.
    readonly property var sinks: Pipewire.nodes.values
        .filter(n => n.isSink && n.audio && !n.isStream)
        .sort((a, b) => root.nodeLabel(a).localeCompare(root.nodeLabel(b)))

    readonly property int sinkIndex: root.sinks.findIndex(n => n === root.sink)

    function nodeLabel(node: var): string {
        if (!node) return "";
        return node.description || node.nickname || node.name;
    }

    // Undocumented: a node's `audio` stays empty until the node is tracked.
    PwObjectTracker {
        // Candidates too: an untracked sink has no `audio` and would be filtered out of `sinks`.
        objects: [root.sink, root.source].concat(Pipewire.nodes.values.filter(n => n.isSink && !n.isStream))
    }

    function setVolume(v: real): void {
        if (sink && sink.audio) sink.audio.volume = Math.max(0, Math.min(1.5, v));
    }

    function nudgeVolume(delta: real): void {
        setVolume(volume + delta);
    }

    function toggleMute(): void {
        if (sink && sink.audio) sink.audio.muted = !sink.audio.muted;
    }

    function toggleMicMute(): void {
        if (source && source.audio) source.audio.muted = !source.audio.muted;
    }

    // Sets the configured default, which survives the device dropping out and coming back.
    function setSink(node: var): void {
        if (node) Pipewire.preferredDefaultAudioSink = node;
    }

    function cycleSink(step: int): void {
        const list = root.sinks;
        if (list.length < 2) return;
        const i = root.sinkIndex;
        root.setSink(list[((i < 0 ? 0 : i + step) % list.length + list.length) % list.length]);
    }

    function volumeGlyph(): string {
        if (muted || volume === 0) return "";
        if (volume < 0.5) return "";
        return "";
    }
}
