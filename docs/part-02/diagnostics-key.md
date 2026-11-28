# Ключ к практике LAB-201

Сопоставьте результаты по наблюдениям. Метки A, B и C назначаются случайно. [Задание](../../exercises/part-02-diagnostics/README.md)

| Диагноз | Признаки в Camunda | Что делать дальше |
| --- | --- | --- |
| Штатный отказ по наличию | Экземпляр `COMPLETED`. В истории завершён `Event_OutOfStock`, а `stockAvailable=false`. | Работа экземпляра уже закончилась. |
| Incident после ошибок Worker | Экземпляр `ACTIVE`, `hasIncident=true`. В истории активна `Task_CheckStock`, а поиск incidents возвращает `JOB_NO_RETRIES` со своим `jobKey`. | Исправить количество на 2, вернуть job одну попытку и разрешить incident. Проверить `COMPLETED` и `Event_StockAvailable` по исходному `processInstanceKey`. [Порядок восстановления](incident-lab.md#порядок-восстановления) |
| Ожидание подтверждения оплаты | Экземпляр `ACTIVE`, `hasIncident=false`. На `Event_CatchPaymentConfirmed` открыта подписка `CREATED` с именем `PaymentConfirmed` и ключом, равным `orderId` заказа. | Запустить `Payment_ConfirmOrder` с этим `orderId`. Сверить возвращённый ключ получателя и `Event_OrderPaymentConfirmed` у исходного экземпляра. [Корреляция оплаты](payment-correlation-lab.md) |

У обоих остановившихся на элементе экземпляров статус `ACTIVE`. Причину различают по активному элементу и наличию incident либо подписки. Повторный запуск заказа создаст отдельный экземпляр, поэтому для восстановления и подтверждения сверяйте исходные ключи.
