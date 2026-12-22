package io.github.liubrom.edt.statuscontrols;

import java.util.ArrayList;
import java.util.List;

import org.eclipse.core.commands.AbstractHandler;
import org.eclipse.core.commands.ExecutionEvent;
import org.eclipse.core.commands.ExecutionException;
import org.eclipse.e4.ui.model.application.MApplication;
import org.eclipse.e4.ui.model.application.ui.MUIElement;
import org.eclipse.e4.ui.model.application.ui.basic.MTrimmedWindow;
import org.eclipse.e4.ui.model.application.ui.menu.MToolBar;
import org.eclipse.jface.dialogs.MessageDialog;
import org.eclipse.jface.viewers.LabelProvider;
import org.eclipse.ui.handlers.HandlerUtil;
import org.eclipse.ui.dialogs.ListSelectionDialog;
import org.osgi.service.prefs.BackingStoreException;

public final class ConfigureHandler extends AbstractHandler {
    @Override
    public Object execute(ExecutionEvent event) throws ExecutionException {
        var window = HandlerUtil.getActiveWorkbenchWindowChecked(event);
        var shell = window.getShell();
        var bars = new ArrayList<MToolBar>();
        var application = window.getWorkbench().getService(MApplication.class);
        if (application != null) {
            for (var candidate : application.getChildren()) {
                if (candidate instanceof MTrimmedWindow model && model.getWidget() == shell) {
                    bars.addAll(StatusBarPreferences.barsIn(model));
                    break;
                }
            }
        }
        if (bars.isEmpty()) {
            MessageDialog.openInformation(shell, "Индикаторы строки состояния",
                    "В этом окне панели MCP и 1С:Напарника не найдены.");
            return null;
        }

        var dialog = ListSelectionDialog.of(bars)
                .title("Индикаторы строки состояния").okButtonTextWhenNoSelection("ОК")
                .message("Отметьте панели, которые нужно показывать.")
                .labelProvider(new LabelProvider() {
                    @Override
                    public String getText(Object element) {
                        return StatusBarPreferences.LABELS.get(((MToolBar) element).getElementId());
                    }
                })
                .preselect(bars.stream().filter(MUIElement::isToBeRendered).toArray())
                .create(shell);
        if (dialog.open() == ListSelectionDialog.OK) {
            var shown = List.of(dialog.getResult());
            try {
                StatusBarPreferences.save(bars, shown);
            } catch (BackingStoreException e) {
                MessageDialog.openError(shell, "Индикаторы строки состояния",
                        "Не удалось сохранить выбор между сеансами: " + e.getMessage());
            }
            StatusBarPreferences.restore(application);
        }
        return null;
    }
}
