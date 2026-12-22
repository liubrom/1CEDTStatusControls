package io.github.liubrom.edt.statuscontrols;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

import org.eclipse.core.runtime.preferences.InstanceScope;
import org.eclipse.e4.ui.model.application.MApplication;
import org.eclipse.e4.ui.model.application.ui.MUIElement;
import org.eclipse.e4.ui.model.application.ui.SideValue;
import org.eclipse.e4.ui.model.application.ui.basic.MTrimBar;
import org.eclipse.e4.ui.model.application.ui.basic.MTrimmedWindow;
import org.eclipse.e4.ui.model.application.ui.menu.MToolBar;
import org.osgi.service.prefs.BackingStoreException;

final class StatusBarPreferences {
    static final Map<String, String> LABELS = Map.of(
            "com.ditrix.edt.mcp.server.statusBar", "MCP и семантический поиск",
            "com.e1c.edt.ai.ui.statusBar", "1С:Напарник");

    private static final String PLUGIN_ID = "io.github.liubrom.edt.statuscontrols";

    private StatusBarPreferences() {
    }

    static List<MToolBar> barsIn(MTrimmedWindow window) {
        var result = new ArrayList<MToolBar>();
        for (MTrimBar trim : window.getTrimBars()) {
            if (trim.getSide() == SideValue.BOTTOM) {
                result.addAll(barsIn(trim));
            }
        }
        return result;
    }

    private static List<MToolBar> barsIn(MTrimBar trim) {
        var result = new ArrayList<MToolBar>();
        for (MUIElement child : trim.getChildren()) {
            if (child instanceof MToolBar bar && bar.getElementId() != null
                    && LABELS.containsKey(bar.getElementId())) {
                result.add(bar);
            }
        }
        return result;
    }

    static void save(List<MToolBar> bars, List<Object> shown) throws BackingStoreException {
        var preferences = InstanceScope.INSTANCE.getNode(PLUGIN_ID);
        for (MToolBar bar : bars) {
            preferences.putBoolean(bar.getElementId(), shown.contains(bar));
        }
        preferences.flush();
    }

    static void restore(MApplication application) {
        for (var candidate : application.getChildren()) {
            if (candidate instanceof MTrimmedWindow window) {
                restore(barsIn(window));
            }
        }
    }

    static void restore(MTrimBar trim) {
        if (trim.getSide() == SideValue.BOTTOM) {
            restore(barsIn(trim));
        }
    }

    private static void restore(List<MToolBar> bars) {
        var preferences = InstanceScope.INSTANCE.getNode(PLUGIN_ID);
        for (MToolBar bar : bars) {
            boolean shown = preferences.getBoolean(bar.getElementId(), bar.isToBeRendered());
            if (shown != bar.isToBeRendered()) {
                bar.setToBeRendered(shown);
            }
        }
    }
}
