#pragma once
#include <QObject>
#include <QAbstractListModel>
#include <QVector>
#include <QUrl>
#include <QFutureWatcher>
#include <QPointer>
#include <atomic>
#include <mutex>
#include <QTimer>

struct ImageJob {
    QString source;
    QString target;
    QString canonical;
    QString name;
    qint64 inputBytes = 0;
    qint64 outputBytes = 0;
    int width = 0, height = 0;
    QString status = "Ready";
    QString error;
};

class Converter : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool importing READ importing NOTIFY busyChanged)
    Q_PROPERTY(double progress READ progress NOTIFY progressChanged)
    Q_PROPERTY(QString outputFolder READ outputFolder WRITE setOutputFolder NOTIFY outputFolderChanged)
    Q_PROPERTY(QString mode READ mode WRITE setMode NOTIFY settingsChanged)
    Q_PROPERTY(int quality READ quality WRITE setQuality NOTIFY settingsChanged)
    Q_PROPERTY(int effort READ effort WRITE setEffort NOTIFY settingsChanged)
    Q_PROPERTY(QString performanceMode READ performanceMode WRITE setPerformanceMode NOTIFY settingsChanged)
    Q_PROPERTY(bool verifyLossless READ verifyLossless WRITE setVerifyLossless NOTIFY settingsChanged)
    Q_PROPERTY(bool skipLarger READ skipLarger WRITE setSkipLarger NOTIFY settingsChanged)
    Q_PROPERTY(bool exactAlpha READ exactAlpha WRITE setExactAlpha NOTIFY settingsChanged)
    Q_PROPERTY(bool recursive READ recursive WRITE setRecursive NOTIFY settingsChanged)
    Q_PROPERTY(bool dark READ dark WRITE setDark NOTIFY settingsChanged)
    Q_PROPERTY(bool removeWhite READ removeWhite WRITE setRemoveWhite NOTIFY settingsChanged)
    Q_PROPERTY(int whiteTolerance READ whiteTolerance WRITE setWhiteTolerance NOTIFY settingsChanged)
    Q_PROPERTY(QString summary READ summary NOTIFY summaryChanged)
public:
    enum Roles { NameRole=Qt::UserRole+1, PathRole, ThumbnailRole, InputRole, OutputRole, StatusRole, DimensionsRole, ErrorRole };
    explicit Converter(QObject *parent=nullptr);
    ~Converter() override;
    int rowCount(const QModelIndex &parent=QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int,QByteArray> roleNames() const override;
    bool busy() const { return m_busy; }
    bool importing() const { return m_importing; }
    double progress() const { return m_progress; }
    QString outputFolder() const { return m_outputFolder; }
    QString mode() const { return m_mode; }
    int quality() const { return m_quality; }
    int effort() const { return m_effort; }
    QString performanceMode() const { return m_performanceMode; }
    bool verifyLossless() const { return m_verifyLossless; }
    bool skipLarger() const { return m_skipLarger; }
    bool exactAlpha() const { return m_exactAlpha; }
    bool recursive() const { return m_recursive; }
    bool dark() const { return m_dark; }
    bool removeWhite() const { return m_removeWhite; }
    int whiteTolerance() const { return m_whiteTolerance; }
    void setDark(bool value);
    void setRemoveWhite(bool value);
    void setWhiteTolerance(int value);
    QString summary() const { return m_summary; }
    void setOutputFolder(const QString &folder);
    void setMode(const QString &mode);
    void setQuality(int value);
    void setEffort(int value);
    void setPerformanceMode(const QString &value);
    void setVerifyLossless(bool value);
    void setSkipLarger(bool value);
    void setExactAlpha(bool value);
    void setRecursive(bool value);
    Q_INVOKABLE void addUrls(const QList<QUrl> &urls);
    Q_INVOKABLE void addFiles(const QStringList &paths);
    Q_INVOKABLE void removeAt(int row);
    Q_INVOKABLE void clear();
    Q_INVOKABLE void convertAll();
    Q_INVOKABLE void cancel();
    Q_INVOKABLE void revealOutput();
    Q_INVOKABLE void preset(const QString &name);
    Q_INVOKABLE QString readableBytes(qint64 bytes) const;
signals:
    void countChanged(); void busyChanged(); void progressChanged(); void outputFolderChanged();
    void settingsChanged(); void summaryChanged(); void notice(QString message);
private:
    QVector<ImageJob> m_jobs;
    bool m_busy=false, m_skipLarger=true, m_exactAlpha=true, m_recursive=true;
    bool m_dark=true, m_removeWhite=false, m_importing=false;
    int m_done=0, m_skipped=0, m_failed=0, m_processed=0;
    qint64 m_convertedInput=0, m_convertedOutput=0;
    int m_whiteTolerance=20;
    int m_quality=92, m_effort=5;
    bool m_verifyLossless=true;
    QString m_performanceMode="balanced";
    double m_progress=0;
    QString m_mode="lossless", m_outputFolder, m_summary="Add images to get started";
    std::atomic_bool m_cancelled{false};
    QFutureWatcher<void> m_worker;
    QFutureWatcher<QVector<ImageJob>> m_importWorker;
    void setBusy(bool busy);
    void refreshSummary();
    void trackJob(const ImageJob &job, int direction);
    struct ConversionResult { int row; qint64 outputBytes; QString status; QString error; };
    std::mutex m_resultsMutex;
    QVector<ConversionResult> m_pendingResults;
    QTimer m_resultTimer;
    void flushResults();
};
