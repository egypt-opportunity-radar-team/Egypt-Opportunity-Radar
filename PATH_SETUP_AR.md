# تشغيل المشروع من المسار المحدد

فك ضغط المشروع بحيث يصبح مجلد المشروع الرئيسي:

`D:\Egypt-Opportunity-Radar-Task3`

لا تغيّر أسماء المجلدات الداخلية أو أماكن ملفات البيانات.

## Python وSQLite

يستخدم الدفتران نفس `BASE_DIR`:

```python
BASE_DIR = Path(r"D:\Egypt-Opportunity-Radar-Task3")
```

كل مسارات البيانات وقاعدة SQLite وملفات النتائج تُبنى من هذا المسار. لا تحتاج إلى تعديل أي مسار داخل الدفترين.

## MySQL Workbench

افتح الملف التالي:

`sql/00_RUN_ALL_IN_WORKBENCH.sql`

اترك دون تحديد أي جزء من النص، ثم اضغط زر Execute (علامة البرق) لتشغيل السكربت كاملًا. الملف ينفذ بالترتيب:

1. إنشاء قاعدة البيانات والجداول إذا لم تكن موجودة.
2. حذف الصفوف السابقة بالترتيب الآمن للعلاقات.
3. استيراد ملفات CSV من `D:/Egypt-Opportunity-Radar-Task3/data/sql_ready/`.
4. تحميل درجات Python والأوزان المشتركة.
5. تنفيذ تحليلات Q1–Q10.

لا توجد مسارات Placeholder أو سكربتات لتوليد المسارات. المسارات مكتوبة مسبقًا على D:.

## إعداد لمرة واحدة في Workbench

يجب السماح بـ`LOAD DATA LOCAL INFILE` في Workbench والخادم:

- في Edit Connection → Advanced → Others أضف `OPT_LOCAL_INFILE=1` ثم أعد الاتصال.
- على الخادم، يجب أن تكون قيمة `local_infile` هي `ON`. افحصها بالأمر `SHOW GLOBAL VARIABLES LIKE 'local_infile';`.

ملفات SQL النشطة لا تستخدم `WITH` أو Window Functions، وتستهدف MySQL 5.7 أو أحدث. لم يتم اختبار اتصال بخادم MySQL فعلي داخل بيئة إعداد الملفات؛ يلزم نجاح إعداد `LOCAL INFILE` على جهاز التشغيل.
