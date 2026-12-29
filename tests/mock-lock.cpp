// SPDX-License-Identifier: BSD-2-Clause
// Run only inside the test's private dbus-run-session.
#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusVirtualObject>
#include <QTimer>
#include <QVariant>

constexpr auto service = "org.freedesktop.ScreenSaver";
constexpr auto path = "/ScreenSaver";

class MockLock final : public QDBusVirtualObject {
    bool started = false;
    bool locked = true;

public:
    QString introspect(const QString &) const override {
        return R"(<interface name="org.freedesktop.ScreenSaver">
            <method name="GetActive"><arg direction="out" type="b"/></method>
            <signal name="ActiveChanged"><arg type="b"/></signal>
        </interface>)";
    }

    bool handleMessage(const QDBusMessage &message, const QDBusConnection &bus) override {
        if (message.interface() != service || message.member() != "GetActive")
            return false;
        bus.send(message.createReply(QVariant(locked)));
        if (!started) {
            started = true;
            for (int ms : {900, 1800, 2700}) {
                QTimer::singleShot(ms, this, [this, bus] {
                    locked = !locked;
                    auto signal = QDBusMessage::createSignal(path, service, "ActiveChanged");
                    signal << locked;
                    bus.send(signal);
                });
            }
        }
        return true;
    }
};

int main(int argc, char **argv) {
    QCoreApplication app(argc, argv);
    auto bus = QDBusConnection::sessionBus();
    MockLock lock;
    if (!bus.registerVirtualObject(path, &lock) || !bus.registerService(service))
        return 1;
    QTimer::singleShot(12000, &app, &QCoreApplication::quit);
    return app.exec();
}
