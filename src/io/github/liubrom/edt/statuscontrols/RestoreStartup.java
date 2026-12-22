package io.github.liubrom.edt.statuscontrols;

import org.eclipse.e4.core.services.events.IEventBroker;
import org.eclipse.e4.ui.model.application.MApplication;
import org.eclipse.e4.ui.model.application.ui.SideValue;
import org.eclipse.e4.ui.model.application.ui.basic.MTrimBar;
import org.eclipse.e4.ui.workbench.UIEvents;
import org.eclipse.ui.IStartup;
import org.eclipse.ui.PlatformUI;

public final class RestoreStartup implements IStartup {
    @Override
    public void earlyStartup() {
        var workbench = PlatformUI.getWorkbench();
        var display = workbench.getDisplay();

        display.asyncExec(() -> {
            var application = workbench.getService(MApplication.class);
            if (application == null) {
                return;
            }

            var broker = workbench.getService(IEventBroker.class);
            if (broker != null) {
                // Contributions can be added after the initial workbench restoration.
                broker.subscribe(UIEvents.ElementContainer.TOPIC_CHILDREN, event -> {
                    if (event.getProperty(UIEvents.EventTags.ELEMENT) instanceof MTrimBar trim
                            && trim.getSide() == SideValue.BOTTOM) {
                        display.asyncExec(() -> StatusBarPreferences.restore(trim));
                    }
                });
            }

            StatusBarPreferences.restore(application);
        });
    }
}
