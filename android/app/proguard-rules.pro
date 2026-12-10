# The ads SDK starts WorkManager, whose Room database is created by
# reflection (WorkDatabase_Impl). Without these rules R8 strips it and the
# release app crashes on launch.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
