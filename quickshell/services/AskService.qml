pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// A singleton, so an answer keeps coming after shell.qml destroys the closed overlay.
Singleton {
    id: root

    readonly property string sessionsDir: Quickshell.env("HOME") + "/.local/state/quickshell-ask/sessions"
    readonly property string indexPath: root.sessionsDir + "/index.jsonl"
    readonly property string dotfilesDir: Quickshell.env("HOME") + "/dotfiles"
    function sessionPath(id) { return root.sessionsDir + "/" + id + ".jsonl"; }
    function newId() { return "qsask-" + Date.now() + "-" + Math.floor(Math.random() * 1000); }

    // [{id, createdAt}], newest first.
    property var sessionList: []
    // -1 = a new, not yet registered conversation; else an index into sessionList.
    property int currentIndex: -1
    property string currentSessionId: root.newId()

    property var messages: []
    property string error: ""
    property bool running: false
    // The streaming answer, only while its conversation is the one on screen.
    property string partialAnswer: ""

    // {sid, buffer} of the ask() in flight, so switching conversations can't mix up transcripts.
    property var _askCtx: null

    function parseLines(text) {
        const out = [];
        for (const line of text.split("\n")) {
            if (line.trim() === "") continue;
            try {
                out.push(JSON.parse(line));
            } catch (e) {
                // skip a malformed line rather than lose the rest
            }
        }
        return out;
    }

    Component.onCompleted: {
        indexLoader.command = ["sh", "-c", 'test -f "$1" && cat "$1"', "load", root.indexPath];
        indexLoader.running = true;
    }

    Process {
        id: indexLoader
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const loaded = root.parseLines(text);
                loaded.reverse(); // file is append-only oldest-first; show newest-first
                root.sessionList = loaded;
            }
        }
    }

    function startNewConversation(): void {
        root.currentIndex = -1;
        root.currentSessionId = root.newId();
        root.messages = [];
        root.error = "";
        root.partialAnswer = "";
    }

    function registerCurrent(): void {
        if (root.currentIndex !== -1) return; // already a real, past conversation
        const rec = {id: root.currentSessionId, createdAt: new Date().toISOString()};
        root.sessionList = [rec].concat(root.sessionList);
        root.currentIndex = 0;
        root.appendLine(root.indexPath, rec);
    }

    function appendLine(path: string, record: var): void {
        Quickshell.execDetached(["sh", "-c",
            'mkdir -p "$(dirname "$2")" && printf "%s\\n" "$1" >> "$2"',
            "append", JSON.stringify(record), path]);
    }

    function appendHistory(sessionId: string, role: string, text: string): void {
        root.appendLine(root.sessionPath(sessionId), {role: role, text: text});
    }

    function switchTo(index: int): void {
        const clamped = Math.max(-1, Math.min(index, root.sessionList.length - 1));
        if (clamped === root.currentIndex) return;
        root.currentIndex = clamped;
        root.error = "";
        if (clamped === -1) {
            root.currentSessionId = root.newId();
            root.messages = [];
        } else {
            root.currentSessionId = root.sessionList[clamped].id;
            sessionLoader.running = false;
            sessionLoader.command = ["sh", "-c", 'test -f "$1" && cat "$1"',
                "load", root.sessionPath(root.currentSessionId)];
            sessionLoader.running = true;
        }
        // Coming back to the conversation still being answered: show its text so far.
        root.partialAnswer = root.running && root._askCtx.sid === root.currentSessionId ? root._askCtx.buffer : "";
    }

    Process {
        id: sessionLoader
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.messages = root.parseLines(text)
        }
    }

    function ask(question: string): void {
        if (question.trim() === "" || root.running) return;
        root.registerCurrent();
        const sid = root.currentSessionId;
        root.messages = root.messages.concat([{role: "you", text: question}]);
        root.appendHistory(sid, "you", question);
        root.error = "";
        root.partialAnswer = "";
        root.running = true;
        root._askCtx = {sid: sid, buffer: ""};
        // stdin from /dev/null: otherwise pi -p waits seconds for piped input.
        proc.command = ["sh", "-c",
            'exec pi --session-id "$2" --tools read,grep,find,ls --mode json -p "$1" < /dev/null',
            "ask", question, sid];
        proc.workingDirectory = root.dotfilesDir;
        proc.running = true;
    }

    Process {
        id: proc
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => {
                if (line.trim() === "") return;
                let event;
                try {
                    event = JSON.parse(line);
                } catch (e) {
                    return; // stray non-JSON output -- ignore rather than crash the parser
                }
                const ame = event.assistantMessageEvent;
                if (event.type !== "message_update" || !ame || ame.type !== "text_delta") return;
                const ctx = root._askCtx;
                ctx.buffer += ame.delta;
                if (ctx.sid === root.currentSessionId) root.partialAnswer = ctx.buffer;
            }
        }
        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                // pi prints this the first time a --session-id is used; harmless.
                const t = text.trim();
                const ctx = root._askCtx;
                if (t !== "" && t.indexOf("No project session found") < 0 && ctx.sid === root.currentSessionId)
                    root.error = t;
            }
        }
        onExited: exitCode => {
            root.running = false;
            const ctx = root._askCtx;
            const onScreen = ctx.sid === root.currentSessionId;
            if (ctx.buffer !== "") {
                root.appendHistory(ctx.sid, "ai", ctx.buffer);
                if (onScreen) {
                    root.messages = root.messages.concat([{role: "ai", text: ctx.buffer}]);
                    root.partialAnswer = "";
                }
            }
            if (exitCode !== 0 && onScreen && root.error === "")
                root.error = "pi exited with code " + exitCode;
        }
    }

    // Detached: a shared Process ignored requests while an earlier terminal was open.
    function openInTerminal(sessionId: string): void {
        Quickshell.execDetached(["kitty", "--directory", root.dotfilesDir, "-e", "sh", "-c",
            'exec pi --session-id "$1" --tools read,grep,find,ls', "term", sessionId]);
    }
}
