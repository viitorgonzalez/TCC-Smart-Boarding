package com.smartboarding.smartboarding_api.domain.notification.port.out;

import com.smartboarding.smartboarding_api.domain.notification.entity.DeviceToken;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface DeviceTokenRepositoryPort {
    DeviceToken save(DeviceToken deviceToken);
    Optional<DeviceToken> findByToken(String token);
    List<DeviceToken> findByUserId(UUID userId);
    List<String> findAllTokens();

    /** Aparelhos dos membros da rota: destino de todo aviso de rota (Tabela 4.12). */
    List<String> findTokensOfRouteMembers(UUID routeId);

    /** Aparelhos dos inscritos ativos da lista: destino das ações do trajeto. */
    List<String> findTokensOfActiveEntries(UUID dailyListId);
    void deleteByUserId(UUID userId);

    /** Logout de um aparelho: os outros aparelhos da conta continuam recebendo. */
    void deleteByUserIdAndToken(UUID userId, String token);

    /** Aparelhos que o FCM declarou sem volta (desinstalado, token inválido). */
    void deleteByTokenIn(List<String> tokens);
}
