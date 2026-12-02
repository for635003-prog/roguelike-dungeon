import com.sun.jdi.Bootstrap;
import com.sun.jdi.ClassType;
import com.sun.jdi.Location;
import com.sun.jdi.Method;
import com.sun.jdi.ObjectReference;
import com.sun.jdi.ReferenceType;
import com.sun.jdi.StackFrame;
import com.sun.jdi.ThreadReference;
import com.sun.jdi.VMDisconnectedException;
import com.sun.jdi.Value;
import com.sun.jdi.VirtualMachine;
import com.sun.jdi.connect.Connector;
import com.sun.jdi.connect.LaunchingConnector;
import com.sun.jdi.event.BreakpointEvent;
import com.sun.jdi.event.ClassPrepareEvent;
import com.sun.jdi.event.Event;
import com.sun.jdi.event.EventSet;
import com.sun.jdi.event.VMDeathEvent;
import com.sun.jdi.event.VMDisconnectEvent;
import com.sun.jdi.request.BreakpointRequest;
import com.sun.jdi.request.ClassPrepareRequest;
import com.sun.jdi.request.EventRequest;
import com.sun.jdi.request.EventRequestManager;

import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

// The rooms mode: runs LevelGenOracle --rooms in a second JVM under the JDK's debugger interface and
// stops it at the line of RegularLevel.build() where the builder's rooms go to the painter,
//     return painter().paint(this, rooms);
// where LevelGenOracle.builtRooms(this, initRooms) records them before a single room is shifted or
// painted. A breakpoint observes the original without changing it, which no subclass or stub could
// do here: the level is created inside Dungeon.newLevel() and the rooms only live in its fields.
public class LevelGenRooms {

	static final String LEVEL = "com.shatteredpixel.shatteredpixeldungeon.levels.RegularLevel";
	static final String LEVEL_FILE = "com/shatteredpixel/shatteredpixeldungeon/levels/RegularLevel.java";
	static final String MARK = "return painter().paint(this, rooms);";

	public static void main(String[] args) throws Exception {
		Path src = Path.of(System.getProperty("levelgen.source"), LEVEL_FILE);
		int line = lineOf(src, MARK);

		LaunchingConnector connector = Bootstrap.virtualMachineManager().defaultConnector();
		Map<String, Connector.Argument> a = connector.defaultArguments();
		StringBuilder main = new StringBuilder("LevelGenOracle --rooms");
		for (String arg : args) {
			if (!arg.equals("--rooms")) {
				main.append(" \"").append(arg).append('"');
			}
		}
		a.get("main").setValue(main.toString());
		a.get("options").setValue("-cp \"" + System.getProperty("java.class.path") + "\""
				+ " --add-opens java.base/java.util=ALL-UNNAMED");
		VirtualMachine vm = connector.launch(a);

		Thread out = pump(vm.process().getInputStream(), System.out);
		Thread err = pump(vm.process().getErrorStream(), System.err);

		EventRequestManager erm = vm.eventRequestManager();
		ClassPrepareRequest prepare = erm.createClassPrepareRequest();
		prepare.addClassFilter(LEVEL);
		prepare.enable();
		vm.resume();

		int breaks = 0;
		boolean failed = false;
		try {
			loop:
			while (true) {
				EventSet set = vm.eventQueue().remove();
				for (Event e : set) {
					if (e instanceof ClassPrepareEvent) {
						ReferenceType t = ((ClassPrepareEvent) e).referenceType();
						List<Location> at = t.locationsOfLine(line);
						if (at.isEmpty()) {
							throw new IllegalStateException("no code at " + LEVEL_FILE + ":" + line);
						}
						BreakpointRequest br = erm.createBreakpointRequest(at.get(0));
						br.setSuspendPolicy(EventRequest.SUSPEND_EVENT_THREAD);
						br.enable();
						prepare.disable();
					} else if (e instanceof BreakpointEvent) {
						breaks++;
						ThreadReference th = ((BreakpointEvent) e).thread();
						StackFrame frame = th.frame(0);
						ObjectReference level = frame.thisObject();
						Value initRooms = frame.getValue(frame.visibleVariableByName("initRooms"));
						ClassType oracle = (ClassType) vm.classesByName("LevelGenOracle").get(0);
						Method m = oracle.methodsByName("builtRooms").get(0);
						oracle.invokeMethod(th, m, java.util.Arrays.asList(level, initRooms),
								ObjectReference.INVOKE_SINGLE_THREADED);
					} else if (e instanceof VMDeathEvent || e instanceof VMDisconnectEvent) {
						break loop;
					}
				}
				set.resume();
			}
		} catch (VMDisconnectedException e) {
			// the program has ended
		} catch (Exception e) {
			e.printStackTrace();
			failed = true;
			try {
				vm.exit(1);
			} catch (VMDisconnectedException ignored) {
			}
		}
		int code = vm.process().waitFor();
		out.join();
		err.join();
		if (breaks == 0 && code == 0) {
			System.err.println("the breakpoint at " + LEVEL_FILE + ":" + line + " was never hit");
			code = 1;
		}
		System.exit(failed ? 1 : code);
	}

	static int lineOf(Path file, String mark) throws Exception {
		List<String> lines = Files.readAllLines(file, StandardCharsets.UTF_8);
		int found = -1;
		for (int i = 0; i < lines.size(); i++) {
			if (lines.get(i).trim().equals(mark)) {
				if (found != -1) {
					throw new IllegalStateException(mark + " is in " + file + " twice");
				}
				found = i + 1;
			}
		}
		if (found == -1) {
			throw new IllegalStateException(mark + " is not in " + file);
		}
		return found;
	}

	static Thread pump(InputStream in, OutputStream to) {
		Thread t = new Thread(() -> {
			byte[] buf = new byte[1 << 16];
			try {
				int n;
				while ((n = in.read(buf)) > 0) {
					to.write(buf, 0, n);
				}
				to.flush();
			} catch (Exception ignored) {
			}
		});
		t.start();
		return t;
	}
}
